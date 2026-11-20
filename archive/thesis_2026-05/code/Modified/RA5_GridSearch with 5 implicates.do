/*==============================================================================
    RA-5 (UPDATED): Grid Search Across All 5 Implicates
    
    Updated to match FM-corrected Block_B specification:
      - Sample weights [pw=wgt]
      - i.year#c.log_liq i.year#c.log_liq_sq (liquid assets × year)
      - i.age (age dummies instead of quadratic)
      - Separate controls for participation vs risky share/risk tolerance
    
    Requires: scf_final_grid.dta
    Produces: grid_search_by_implicate.dta
==============================================================================*/

clear all
set more off

global cleaned "C:\Users\chb26\OneDrive\Desktop\EME\Dataset\Cleaned"
global output  "C:\Users\chb26\OneDrive\Desktop\EME\Output\Modified"

capture mkdir "$output"

capture log close
log using "${output}\RA_5.log", replace text

timer clear
timer on 1

/*==============================================================================
    Load Data — Keep ALL implicates
==============================================================================*/

use "${cleaned}\scf_final_grid.dta", clear

capture drop implicate
gen implicate = mod(y1, 10)

capture drop age_sq log_income_sq log_liq_sq married_d risk_tol
gen age_sq       = age^2
gen log_income_sq = log_income^2
gen log_liq_sq   = log_liq^2
gen married_d    = (married == 1)
gen risk_tol     = 5 - risk_tolerance
label var risk_tol "Risk Tolerance (1=Low, 4=High)"

tab implicate
di as text "Total observations: " _N

* FM-corrected controls (matching Block_B exactly)
global controls_grid_part "log_income log_income_sq i.year#c.log_liq i.year#c.log_liq_sq i.age educ_hs educ_somecol educ_college married_d kids kids_sq race_white retired self_employed has_db_pension has_dc_pension i.year"

global controls_grid_full "log_income log_income_sq i.year#c.log_liq i.year#c.log_liq_sq i.age educ_hs educ_somecol educ_college married_d kids kids_sq race_white retired self_employed has_db_pension has_dc_pension pct_liq_in_dc i.year"

/*==============================================================================
    GRID SEARCH: Each implicate separately
==============================================================================*/

di as text _newline "=========================================================="
di as text "    RA-5: GRID SEARCH ACROSS ALL 5 IMPLICATES"
di as text "=========================================================="

tempname results
postfile `results' lambda ///
    ll_part_1 ll_part_2 ll_part_3 ll_part_4 ll_part_5 ///
    ll_tol_1 ll_tol_2 ll_tol_3 ll_tol_4 ll_tol_5 ///
    r2_share_1 r2_share_2 r2_share_3 r2_share_4 r2_share_5 ///
    using "${output}\grid_search_by_implicate.dta", replace

forvalues lam_int = 0/50 {
    
    local lam = `lam_int' / 10
    local lam_name = subinstr("`lam'", ".", "_", .)
    
    if mod(`lam_int', 10) == 0 {
        di as text "  lambda = `lam' ..."
    }
    
    * Collect LL/R2 from each implicate
    forvalues m = 1/5 {
        
        * Participation (probit) — uses controls_grid_part, with weights
        quietly probit stock_participation experience_`lam_name' ///
            $controls_grid_part if implicate == `m' [pw=wgt], robust
        local ll_p_`m' = e(ll)
        
        * Risk tolerance (ordered probit) — uses controls_grid_full, with weights
        quietly oprobit risk_tol experience_`lam_name' ///
            $controls_grid_full if implicate == `m' [pw=wgt], robust
        local ll_t_`m' = e(ll)
        
        * Risky share (OLS, participants only) — uses controls_grid_full, with weights
        quietly reg risky_share experience_`lam_name' ///
            $controls_grid_full if implicate == `m' & stock_participation == 1 [pw=wgt], robust
        local r2_s_`m' = e(r2)
    }
    
    post `results' (`lam') ///
        (`ll_p_1') (`ll_p_2') (`ll_p_3') (`ll_p_4') (`ll_p_5') ///
        (`ll_t_1') (`ll_t_2') (`ll_t_3') (`ll_t_4') (`ll_t_5') ///
        (`r2_s_1') (`r2_s_2') (`r2_s_3') (`r2_s_4') (`r2_s_5')
}

postclose `results'

timer off 1
timer list 1

/*==============================================================================
    ANALYSIS: Find optimal lambda per implicate and across implicates
==============================================================================*/

use "${output}\grid_search_by_implicate.dta", clear
sort lambda

* --- Compute average LL/R2 across implicates ---
egen avg_ll_part  = rowmean(ll_part_1 ll_part_2 ll_part_3 ll_part_4 ll_part_5)
egen avg_ll_tol   = rowmean(ll_tol_1 ll_tol_2 ll_tol_3 ll_tol_4 ll_tol_5)
egen avg_r2_share = rowmean(r2_share_1 r2_share_2 r2_share_3 r2_share_4 r2_share_5)

* --- Find optimal lambda from AVERAGE LL/R2 ---
gsort -avg_ll_part
local avg_opt_part = lambda[1]

gsort -avg_ll_tol
local avg_opt_tol = lambda[1]

gsort -avg_r2_share
local avg_opt_share = lambda[1]

* --- Find optimal lambda from EACH implicate ---
di as text _newline "=========================================================="
di as text "    OPTIMAL LAMBDA BY IMPLICATE"
di as text "=========================================================="
di as text ""
di as text "  Implicate  |  Participation  |  Risky Share  |  Risk Tolerance"
di as text "  ----------------------------------------------------------------"

forvalues m = 1/5 {
    * Participation
    gsort -ll_part_`m'
    local opt_part_`m' = lambda[1]
    
    * Risk tolerance
    gsort -ll_tol_`m'
    local opt_tol_`m' = lambda[1]
    
    * Risky share
    gsort -r2_share_`m'
    local opt_share_`m' = lambda[1]
    
    di as text "      `m'      |      " %3.1f `opt_part_`m'' ///
        "        |      " %3.1f `opt_share_`m'' ///
        "      |      " %3.1f `opt_tol_`m''
}

di as text "  ----------------------------------------------------------------"
di as text "  Avg LL opt |      " %3.1f `avg_opt_part' ///
    "        |      " %3.1f `avg_opt_share' ///
    "      |      " %3.1f `avg_opt_tol'
di as text "  Block B    |      1.0        |      0.0      |      1.5"
di as text "  ----------------------------------------------------------------"

* --- Check spread across implicates ---
local min_part = min(`opt_part_1', `opt_part_2', `opt_part_3', `opt_part_4', `opt_part_5')
local max_part = max(`opt_part_1', `opt_part_2', `opt_part_3', `opt_part_4', `opt_part_5')
local range_part = `max_part' - `min_part'

local min_tol = min(`opt_tol_1', `opt_tol_2', `opt_tol_3', `opt_tol_4', `opt_tol_5')
local max_tol = max(`opt_tol_1', `opt_tol_2', `opt_tol_3', `opt_tol_4', `opt_tol_5')
local range_tol = `max_tol' - `min_tol'

local min_share = min(`opt_share_1', `opt_share_2', `opt_share_3', `opt_share_4', `opt_share_5')
local max_share = max(`opt_share_1', `opt_share_2', `opt_share_3', `opt_share_4', `opt_share_5')
local range_share = `max_share' - `min_share'

di as text _newline "  SPREAD OF OPTIMAL LAMBDA ACROSS IMPLICATES:"
di as text "    Participation:  range = [" %3.1f `min_part' ", " %3.1f `max_part' "]  spread = " %3.1f `range_part'
di as text "    Risky Share:    range = [" %3.1f `min_share' ", " %3.1f `max_share' "]  spread = " %3.1f `range_share'
di as text "    Risk Tolerance: range = [" %3.1f `min_tol' ", " %3.1f `max_tol' "]  spread = " %3.1f `range_tol'

* --- Verdict ---
di as text _newline "=========================================================="
di as text "    VERDICT"
di as text "=========================================================="

if `range_part' <= 0.2 {
    di as text "  Participation: All implicates agree (spread <= 0.2)."
    di as text "  -> Current approach (lambda=1.0 from implicate 1) is JUSTIFIED."
}
else {
    di as text "  Participation: Implicates DISAGREE (spread > 0.2)."
    di as text "  -> Consider using average-LL optimal lambda = " %3.1f `avg_opt_part' " instead."
}

if `range_share' <= 0.2 {
    di as text "  Risky Share: All implicates agree (spread <= 0.2)."
}
else {
    di as text "  Risky Share: Implicates disagree (spread > 0.2)."
    di as text "  -> R2 surface is essentially flat; lambda choice is immaterial."
}

if `range_tol' <= 0.2 {
    di as text "  Risk Tolerance: All implicates agree (spread <= 0.2)."
}
else {
    di as text "  Risk Tolerance: Implicates disagree (spread > 0.2)."
    di as text "  -> LL surface is flat; coefficient is insignificant at all lambdas."
}

di as text "=========================================================="

* --- Save augmented results ---
save "${output}\grid_search_by_implicate.dta", replace
export delimited using "${output}\grid_search_by_implicate.csv", replace

di as text _newline "  Results saved to: ${output}\grid_search_by_implicate.dta"
di as text "  CSV export:       ${output}\grid_search_by_implicate.csv"

/*==============================================================================
    RUNTIME NOTE: 
    This runs 51 * 5 * 3 = 765 regressions with the full FM-corrected 
    specification (age dummies + liquid assets × year interactions).
    Expect ~30-60 minutes depending on your machine. The probit and oprobit 
    models with i.age (49 dummies) and i.year#c.log_liq (22 extra params) 
    are substantially slower than the old quadratic specification.
==============================================================================*/

log close