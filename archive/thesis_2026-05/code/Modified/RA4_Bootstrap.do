/*==============================================================================
    RA-4: Pairs Bootstrap for (lambda, beta)
    
    Implements a pairs (nonparametric) bootstrap for the joint sampling
    distribution of the memory-weighting parameter lambda and the experience
    coefficient beta. For each bootstrap replication:
      1. Resample households with replacement (keeping all 5 implicates together)
      2. Run a local grid search over lambda in a narrow window around the
         point estimate to identify lambda* (the sub-sample optimum)
      3. At lambda*, estimate beta on each of the 5 implicates and combine
         via Rubin's Rules
      4. Store (lambda*, beta*, se_beta*) for each of 5 specifications:
         - pooled participation
         - pre-2008 participation
         - post-2008 participation
         - pooled asymmetric (joint gains/losses)
         - pre-2008 asymmetric
         - post-2008 asymmetric
    
    DESIGN CHOICES:
      - Warm-start local grid: ±0.2 around point estimate, step 0.1 (5 points).
        If optimum at edge, widen to ±0.5. If still at edge, flag replication.
      - Resampling is by household ID (`yy1`), keeping all 5 implicates together.
      - Uses SCF sample weights [pw=wgt] inside each probit.
      - 200 replications.
    
    RUNTIME: ~8-14 hours on modern hardware. Run overnight.
    
    Requires: scf_final_grid.dta (must contain experience_0, experience_0_1, ...,
              experience_5_0 for pooled; experience_pos_X_X and 
              experience_neg_X_X for asymmetric — see NOTE on asymmetric vars
              below)
    
    Produces: ra4_bootstrap_results.dta  — long format, one row per (rep, spec)
              ra4_bootstrap_cis.csv      — summary CIs for the thesis
==============================================================================*/

clear all
set more off
set matsize 11000

global cleaned "C:\Users\chb26\OneDrive\Desktop\EME\Dataset\Cleaned"
global output  "C:\Users\chb26\OneDrive\Desktop\EME\Output\Modified"

capture mkdir "$output"
capture log close
log using "${output}\RA_4.log", replace text

timer clear
timer on 99

/*==============================================================================
    CONFIGURATION
    
    *** THIS IS THE SMOKE-TEST VERSION. B=2 FOR A QUICK SANITY CHECK. ***
    *** Once verified, change `local B = 2' to `local B = 200' for the full run. ***
==============================================================================*/

* --- Number of bootstrap replications ---
local B = 200

* --- Seed for reproducibility ---
set seed 20260422

* --- Point estimates of lambda (final, locked for main specification) ---
local lam_hat_pool     = 1.0   /* pooled participation (Item 8 decision: keep 1.0) */
local lam_hat_pre      = 1.2   /* pre-2008 participation */
local lam_hat_post     = 0.0   /* post-2008 participation */
local lam_hat_asym_pool = 1.0  /* pooled asymmetric (from Block D) */
local lam_hat_asym_pre  = 1.0
local lam_hat_asym_post = 0.0

* --- Local grid half-width (in lambda units) ---
local grid_hw_narrow = 0.2    /* ±0.2 = 5 candidate points at step 0.1 */
local grid_hw_wide   = 0.5    /* fallback if narrow grid optimum on edge */

/*==============================================================================
    LOAD DATA
==============================================================================*/

use "${cleaned}\scf_final_grid.dta", clear

* Defensively drop any variables that earlier diagnostic runs may have left behind
capture drop hhid hhid_wave hhid_true nimp _nimp

* Implicate identifier
capture drop implicate
gen implicate = mod(y1, 10)

* Household identifier.
* The SCF convention: yy1 is the within-wave household ID, which REPEATS
* across waves. A globally-unique (wave, household) key is (year, yy1).
* Since SCF is a cross-section (same household is NOT re-surveyed across waves),
* this (year, yy1) pair is the correct primitive unit for pairs bootstrap.
capture drop hhid
egen hhid = group(year yy1)

* Quick sanity check: each hhid should have exactly 5 implicate observations.
* The SCF occasionally has households with fewer than 5 implicates due to
* imputation edge cases or upstream missing-value filtering; drop those so
* the bootstrap resampling treats every remaining household identically.
bysort hhid: gen nimp = _N
quietly summ nimp
if r(min) != 5 | r(max) != 5 {
    di as text "  Note: some households have != 5 implicates; dropping them."
    quietly count if nimp != 5
    di as text "  Dropping " r(N) " observations from " r(N) " / nimp households."
    drop if nimp != 5
    * Re-verify
    drop nimp
    bysort hhid: gen nimp = _N
    quietly summ nimp
    if r(min) != 5 | r(max) != 5 {
        di as error "  FATAL: after drop, still not all nimp == 5."
        exit 459
    }
    di as text "  Cleaned: all remaining households have 5 implicates."
}
drop nimp

* Derived variables (same as Block B)
capture drop age_sq log_income_sq log_liq_sq married_d
gen age_sq        = age^2
gen log_income_sq = log_income^2
gen log_liq_sq    = log_liq^2
gen married_d     = (married == 1)

* Pre/post indicator (for sub-period bootstraps)
capture drop post2008
gen post2008 = (year >= 2010)

* Controls (exact match with Block B)
global controls_part "log_income log_income_sq i.year#c.log_liq i.year#c.log_liq_sq i.age educ_hs educ_somecol educ_college married_d kids kids_sq race_white retired self_employed has_db_pension has_dc_pension i.year"

* --- Build list of unique household IDs for resampling ---
preserve
    keep hhid
    duplicates drop
    count
    local N_households = r(N)
    di as text "Number of unique households: `N_households'"
    tempfile hhlist
    save `hhlist'
restore

/*==============================================================================
    NOTE ON ASYMMETRIC EXPERIENCE VARIABLES
    
    This script expects pre-computed variables named:
      experience_pos_X_X   — weighted average of positive annual returns
      experience_neg_X_X  — weighted average of negative annual returns
    
    where X_X is the lambda value with the dot replaced by underscore, e.g.
    experience_pos_1_0 for lambda = 1.0.
    
    If your pipeline (Block D) uses different variable names, adjust the
    locals `v_gains` and `v_losses` inside the asymmetric routines below.
==============================================================================*/

/*==============================================================================
    HELPER PROGRAM: bootstrap_pooled_participation
    
    One bootstrap replication for pooled-sample participation:
      - Runs local grid around lam_hat_pool
      - At optimum, combines beta across 5 implicates via Rubin's Rules
    
    Writes scalars: rep_lam_star, rep_beta_hat, rep_se_beta, rep_flag_edge
==============================================================================*/

capture program drop _bs_pooled_part
program define _bs_pooled_part
    syntax , LAMhat(real) GRIDHWnarrow(real) GRIDHWwide(real) ///
             [CONDITION(string)]
    
    if "`condition'" == "" local condition "1"
    
    * Build candidate lambda grid around lam_hat
    local grid_lo_n = `lamhat' - `gridhwnarrow'
    local grid_hi_n = `lamhat' + `gridhwnarrow'
    if `grid_lo_n' < 0 local grid_lo_n = 0
    if `grid_hi_n' > 5 local grid_hi_n = 5
    
    local best_ll = -1e30
    local best_lam = `lamhat'
    
    forvalues lam10 = `=round(`grid_lo_n'*10)'/`=round(`grid_hi_n'*10)' {
        local lam = `lam10' / 10
        local lamn = subinstr("`lam'", ".", "_", .)
        
        capture confirm variable experience_`lamn'
        if _rc != 0 continue
        
        * Grid search on implicate 1 only (per RA-5 rationale: lambda* is
        * insensitive to implicate choice; Rubin's Rules applied at optimum below).
        capture quietly probit stock_participation experience_`lamn' ///
            $controls_part if implicate == 1 & (`condition') [pw=wgt], robust
        if _rc != 0 continue
        
        local ll_total = e(ll)
        
        if `ll_total' > `best_ll' {
            local best_ll = `ll_total'
            local best_lam = `lam'
        }
    }
    
    * Check if optimum hit the edge of the narrow grid — widen if so
    local edge_flag = 0
    if abs(`best_lam' - `grid_lo_n') < 1e-6 | abs(`best_lam' - `grid_hi_n') < 1e-6 {
        local edge_flag = 1
        
        local grid_lo_w = `lamhat' - `gridhwwide'
        local grid_hi_w = `lamhat' + `gridhwwide'
        if `grid_lo_w' < 0 local grid_lo_w = 0
        if `grid_hi_w' > 5 local grid_hi_w = 5
        
        forvalues lam10 = `=round(`grid_lo_w'*10)'/`=round(`grid_hi_w'*10)' {
            local lam = `lam10' / 10
            local lamn = subinstr("`lam'", ".", "_", .)
            
            capture confirm variable experience_`lamn'
            if _rc != 0 continue
            
            * Wide-fallback grid: implicate 1 only
            capture quietly probit stock_participation experience_`lamn' ///
                $controls_part if implicate == 1 & (`condition') [pw=wgt], robust
            if _rc != 0 continue
            
            local ll_total = e(ll)
            
            if `ll_total' > `best_ll' {
                local best_ll = `ll_total'
                local best_lam = `lam'
            }
        }
    }
    
    * Now compute Rubin's Rules beta at the optimal lambda
    local bestn = subinstr("`best_lam'", ".", "_", .)
    tempname B V
    matrix `B' = J(5, 1, .)
    matrix `V' = J(5, 1, .)
    
    forvalues m = 1/5 {
        capture quietly probit stock_participation experience_`bestn' ///
            $controls_part if implicate == `m' & (`condition') [pw=wgt], robust
        if _rc == 0 {
            matrix `B'[`m', 1] = _b[experience_`bestn']
            matrix `V'[`m', 1] = (_se[experience_`bestn'])^2
        }
    }
    
    mata: st_local("beta_rr", strofreal(mean(st_matrix("`B'"))))
    mata: st_local("W_rr",    strofreal(mean(st_matrix("`V'"))))
    mata: st_local("B_rr",    strofreal(variance(st_matrix("`B'"))))
    
    local V_rr = `W_rr' + (1 + 1/5) * `B_rr'
    local se_rr = sqrt(`V_rr')
    
    * Return to caller via global macros
    global rep_lam_star = `best_lam'
    global rep_beta_hat = `beta_rr'
    global rep_se_beta  = `se_rr'
    global rep_flag_edge = `edge_flag'
end

/*==============================================================================
    HELPER PROGRAM: _bs_asym_participation
    
    Same structure as _bs_pooled_part but fits a joint gains/losses probit
    using experience_pos_X_X and experience_neg_X_X at a single lambda.
    Stores both gain and loss coefficients.
==============================================================================*/

capture program drop _bs_asym
program define _bs_asym
    syntax , LAMhat(real) GRIDHWnarrow(real) GRIDHWwide(real) ///
             [CONDITION(string)]
    
    if "`condition'" == "" local condition "1"
    
    local grid_lo_n = `lamhat' - `gridhwnarrow'
    local grid_hi_n = `lamhat' + `gridhwnarrow'
    if `grid_lo_n' < 0 local grid_lo_n = 0
    if `grid_hi_n' > 5 local grid_hi_n = 5
    
    local best_ll = -1e30
    local best_lam = `lamhat'
    
    forvalues lam10 = `=round(`grid_lo_n'*10)'/`=round(`grid_hi_n'*10)' {
        local lam = `lam10' / 10
        local lamn = subinstr("`lam'", ".", "_", .)
        
        capture confirm variable experience_pos_`lamn'
        if _rc != 0 continue
        capture confirm variable experience_neg_`lamn'
        if _rc != 0 continue
        
        * Grid search on implicate 1 only
        capture quietly probit stock_participation ///
            experience_pos_`lamn' experience_neg_`lamn' ///
            $controls_part if implicate == 1 & (`condition') [pw=wgt], robust
        if _rc != 0 continue
        
        local ll_total = e(ll)
        
        if `ll_total' > `best_ll' {
            local best_ll = `ll_total'
            local best_lam = `lam'
        }
    }
    
    local edge_flag = 0
    if abs(`best_lam' - `grid_lo_n') < 1e-6 | abs(`best_lam' - `grid_hi_n') < 1e-6 {
        local edge_flag = 1
        local grid_lo_w = `lamhat' - `gridhwwide'
        local grid_hi_w = `lamhat' + `gridhwwide'
        if `grid_lo_w' < 0 local grid_lo_w = 0
        if `grid_hi_w' > 5 local grid_hi_w = 5
        
        forvalues lam10 = `=round(`grid_lo_w'*10)'/`=round(`grid_hi_w'*10)' {
            local lam = `lam10' / 10
            local lamn = subinstr("`lam'", ".", "_", .)
            capture confirm variable experience_pos_`lamn'
            if _rc != 0 continue
            capture confirm variable experience_neg_`lamn'
            if _rc != 0 continue
            
            * Wide-fallback grid: implicate 1 only
            capture quietly probit stock_participation ///
                experience_pos_`lamn' experience_neg_`lamn' ///
                $controls_part if implicate == 1 & (`condition') [pw=wgt], robust
            if _rc != 0 continue
            
            local ll_total = e(ll)
            
            if `ll_total' > `best_ll' {
                local best_ll = `ll_total'
                local best_lam = `lam'
            }
        }
    }
    
    * Rubin's Rules on both gain and loss coefficients at best_lam
    local bestn = subinstr("`best_lam'", ".", "_", .)
    tempname Bg Vg Bl Vl
    matrix `Bg' = J(5, 1, .)
    matrix `Vg' = J(5, 1, .)
    matrix `Bl' = J(5, 1, .)
    matrix `Vl' = J(5, 1, .)
    
    forvalues m = 1/5 {
        capture quietly probit stock_participation ///
            experience_pos_`bestn' experience_neg_`bestn' ///
            $controls_part if implicate == `m' & (`condition') [pw=wgt], robust
        if _rc == 0 {
            matrix `Bg'[`m', 1] = _b[experience_pos_`bestn']
            matrix `Vg'[`m', 1] = (_se[experience_pos_`bestn'])^2
            matrix `Bl'[`m', 1] = _b[experience_neg_`bestn']
            matrix `Vl'[`m', 1] = (_se[experience_neg_`bestn'])^2
        }
    }
    
    mata: st_local("bg", strofreal(mean(st_matrix("`Bg'"))))
    mata: st_local("wg", strofreal(mean(st_matrix("`Vg'"))))
    mata: st_local("bwg", strofreal(variance(st_matrix("`Bg'"))))
    mata: st_local("bl", strofreal(mean(st_matrix("`Bl'"))))
    mata: st_local("wl", strofreal(mean(st_matrix("`Vl'"))))
    mata: st_local("bwl", strofreal(variance(st_matrix("`Bl'"))))
    
    local se_g = sqrt(`wg' + (1 + 1/5) * `bwg')
    local se_l = sqrt(`wl' + (1 + 1/5) * `bwl')
    
    global rep_lam_star    = `best_lam'
    global rep_beta_gain   = `bg'
    global rep_se_gain     = `se_g'
    global rep_beta_loss   = `bl'
    global rep_se_loss     = `se_l'
    global rep_flag_edge   = `edge_flag'
end

/*==============================================================================
    BOOTSTRAP MAIN LOOP
    
    Strategy:
      - Preserve the full data once.
      - For each replication, restore; resample households; run the 6 specs;
        post results.
==============================================================================*/

tempname results
postfile `results' rep spec str20 spec_label ///
    lam_star beta_hat se_beta beta_gain se_gain beta_loss se_loss edge_flag ///
    using "${output}\ra4_bootstrap_results.dta", replace

* Spec codes:
*   1 = pooled pooled-participation
*   2 = pre-2008 participation
*   3 = post-2008 participation
*   4 = pooled asymmetric
*   5 = pre-2008 asymmetric
*   6 = post-2008 asymmetric

* Save the base dataset so each replication starts fresh
tempfile basedata
save `basedata'

forvalues rep = 1/`B' {
    
    di as text _newline "====================================================="
    di as text "  BOOTSTRAP REPLICATION `rep' / `B'"
    di as text "====================================================="
    timer on `rep'
    
    * Resample households with replacement
    use `hhlist', clear
    bsample `N_households'
    
    * `bsample' produces `N_households' draws (with replacement) of hhid.
    * Merge with full data to expand — each drawn hhid brings its 5 implicates.
    * We need to preserve the replication index for each draw since a household
    * can be drawn multiple times and we want to treat each draw as a distinct
    * observation.
    gen _draw_id = _n
    tempfile draws
    save `draws'
    
    use `basedata', clear
    joinby hhid using `draws'  /* each original hhid * 5 implicates joins with every matching draw */
    
    * Now the dataset contains (hh_drawn * 5 implicates) rows. Households drawn
    * k times will appear 5k times — correct for pairs-bootstrap semantics.
    
    /*----------------------------------------------------------
        Spec 1: Pooled participation
    ----------------------------------------------------------*/
    di as text "  Spec 1: Pooled participation..."
    _bs_pooled_part, lamhat(`lam_hat_pool') ///
        gridhwnarrow(`grid_hw_narrow') gridhwwide(`grid_hw_wide')
    post `results' (`rep') (1) ("pooled_part") ///
        ($rep_lam_star) ($rep_beta_hat) ($rep_se_beta) ///
        (.) (.) (.) (.) ($rep_flag_edge)
    
    /*----------------------------------------------------------
        Spec 2: Pre-2008 participation
    ----------------------------------------------------------*/
    di as text "  Spec 2: Pre-2008 participation..."
    _bs_pooled_part, lamhat(`lam_hat_pre') ///
        gridhwnarrow(`grid_hw_narrow') gridhwwide(`grid_hw_wide') ///
        condition("post2008 == 0")
    post `results' (`rep') (2) ("pre_part") ///
        ($rep_lam_star) ($rep_beta_hat) ($rep_se_beta) ///
        (.) (.) (.) (.) ($rep_flag_edge)
    
    /*----------------------------------------------------------
        Spec 3: Post-2008 participation
    ----------------------------------------------------------*/
    di as text "  Spec 3: Post-2008 participation..."
    _bs_pooled_part, lamhat(`lam_hat_post') ///
        gridhwnarrow(`grid_hw_narrow') gridhwwide(`grid_hw_wide') ///
        condition("post2008 == 1")
    post `results' (`rep') (3) ("post_part") ///
        ($rep_lam_star) ($rep_beta_hat) ($rep_se_beta) ///
        (.) (.) (.) (.) ($rep_flag_edge)
    
    /*----------------------------------------------------------
        Spec 4: Pooled asymmetric
    ----------------------------------------------------------*/
    di as text "  Spec 4: Pooled asymmetric..."
    _bs_asym, lamhat(`lam_hat_asym_pool') ///
        gridhwnarrow(`grid_hw_narrow') gridhwwide(`grid_hw_wide')
    post `results' (`rep') (4) ("pooled_asym") ///
        ($rep_lam_star) (.) (.) ///
        ($rep_beta_gain) ($rep_se_gain) ($rep_beta_loss) ($rep_se_loss) ///
        ($rep_flag_edge)
    
    /*----------------------------------------------------------
        Spec 5: Pre-2008 asymmetric
    ----------------------------------------------------------*/
    di as text "  Spec 5: Pre-2008 asymmetric..."
    _bs_asym, lamhat(`lam_hat_asym_pre') ///
        gridhwnarrow(`grid_hw_narrow') gridhwwide(`grid_hw_wide') ///
        condition("post2008 == 0")
    post `results' (`rep') (5) ("pre_asym") ///
        ($rep_lam_star) (.) (.) ///
        ($rep_beta_gain) ($rep_se_gain) ($rep_beta_loss) ($rep_se_loss) ///
        ($rep_flag_edge)
    
    /*----------------------------------------------------------
        Spec 6: Post-2008 asymmetric
    ----------------------------------------------------------*/
    di as text "  Spec 6: Post-2008 asymmetric..."
    _bs_asym, lamhat(`lam_hat_asym_post') ///
        gridhwnarrow(`grid_hw_narrow') gridhwwide(`grid_hw_wide') ///
        condition("post2008 == 1")
    post `results' (`rep') (6) ("post_asym") ///
        ($rep_lam_star) (.) (.) ///
        ($rep_beta_gain) ($rep_se_gain) ($rep_beta_loss) ($rep_se_loss) ///
        ($rep_flag_edge)
    
    timer off `rep'
    quietly timer list `rep'
    local rep_time = r(t`rep')
    di as text "  Rep `rep' done in " %6.1f `rep_time' "s"
    
    * Clean up the joined data before next iteration
    clear
}

postclose `results'

/*==============================================================================
    ANALYSIS: Compute confidence intervals
==============================================================================*/

use "${output}\ra4_bootstrap_results.dta", clear

* Flag check: how many replications hit the grid edge?
di as text _newline "====================================================="
di as text "    EDGE FLAG DIAGNOSTIC"
di as text "====================================================="
tab spec_label edge_flag, row
di as text "  Edge flag = 1 means the local grid optimum was on the boundary,"
di as text "  triggering the wide-grid fallback. High rates (>10%) suggest"
di as text "  the point estimate is unrepresentative of the bootstrap distribution."

* Generate per-spec CIs
foreach out in lam_star beta_hat beta_gain beta_loss {
    di as text _newline "  --- `out' ---"
    levelsof spec_label, local(spec_names) clean
    foreach s of local spec_names {
        quietly count if spec_label == "`s'" & !missing(`out')
        local N_s = r(N)
        if `N_s' < 2 continue
        quietly summ `out' if spec_label == "`s'" & !missing(`out')
        local mean_s = r(mean)
        local sd_s   = r(sd)
        local min_s  = r(min)
        local max_s  = r(max)
        _pctile `out' if spec_label == "`s'" & !missing(`out'), p(2.5 50 97.5)
        local p025_s = r(r1)
        local p500_s = r(r2)
        local p975_s = r(r3)
        di as text "    " %-15s "`s'" ///
            "  mean=" %7.3f `mean_s' ///
            "  sd=" %6.3f `sd_s' ///
            "  p025=" %7.3f `p025_s' ///
            "  p500=" %7.3f `p500_s' ///
            "  p975=" %7.3f `p975_s' ///
            "  N=" %3.0f `N_s'
    }
}

* Export summary CSV for the thesis
preserve
    tempfile workdata
    save `workdata'
    
    * Build a row-per-spec summary with mean, sd, and 2.5/50/97.5 percentiles
    * for each outcome of interest.
    tempname summfile
    postfile `summfile' str15 spec_label str10 outcome ///
        mean sd p025 p500 p975 n_reps ///
        using "${output}\ra4_bootstrap_cis.dta", replace
    
    levelsof spec_label, local(all_specs) clean
    foreach s of local all_specs {
        foreach out in lam_star beta_hat beta_gain beta_loss {
            use `workdata', clear
            quietly keep if spec_label == "`s'" & !missing(`out')
            quietly count
            if r(N) < 2 continue
            
            quietly summ `out'
            local m = r(mean)
            local sd = r(sd)
            local n = r(N)
            _pctile `out', p(2.5 50 97.5)
            post `summfile' ("`s'") ("`out'") (`m') (`sd') (r(r1)) (r(r2)) (r(r3)) (`n')
        }
    }
    postclose `summfile'
    
    use "${output}\ra4_bootstrap_cis.dta", clear
    export delimited using "${output}\ra4_bootstrap_cis.csv", replace
restore

di as text _newline "====================================================="
di as text "    RA-4 BOOTSTRAP COMPLETE"
di as text "====================================================="

timer off 99
timer list 99
di as text "  Total runtime: " r(t99) " seconds"

log close
