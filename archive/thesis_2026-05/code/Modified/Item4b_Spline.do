/*==============================================================================
    ITEM 4b: NON-PARAMETRIC WEIGHTING VIA RESTRICTED CUBIC SPLINE
    
    Replaces M&N's parametric power-function weighting w(k, lambda) with a
    flexible restricted cubic spline (RCS) in the lag k.
    
    Structure:
      For each household (i, t), compute three "basis-weighted experience"
      variables exp_sp1, exp_sp2, exp_sp3, where
      
        exp_spj_it = sum_{k=1}^{age-1}  basis_j(k) * R_{t-k}
      
      The three basis functions are from an RCS with 4 knots placed at the
      10th, 50th, 70th, and 95th percentiles of lag k (conventional spline
      knot positions for a 4-knot RCS).
    
    Entering exp_sp1, exp_sp2, exp_sp3 jointly in the probit yields three
    coefficients beta_1, beta_2, beta_3. The implied weighting function is
    
        w_hat(k) = beta_1 * basis_1(k) + beta_2 * basis_2(k) + beta_3 * basis_3(k)
    
    For comparison, we plot w_hat(k) alongside the M&N power-function weights
    w(k, 1.0) = (age - k)^1.0 / sum, both normalised so they cover the same
    range of (age - k).
    
    DECISION RULE:
      If w_hat(k) is visibly monotonically declining in k and similar in shape
      to the M&N power function, the parametric assumption is validated. If
      w_hat(k) is non-monotonic or flat, the parametric assumption is suspect.
    
    Runs on pooled, pre-2008, and post-2008 samples. Implicate 1 only (the
    basis coefficients don't have a closed-form Rubin's Rules aggregation).
    
    Requires: scf_final_grid.dta, Shiller_cleaned.csv
    Produces:
      item4b_spline_results.dta    — basis coefficients by sample
      item4b_spline_weights.dta    — fitted w(k) vs M&N w(k) for plotting
      item4b_spline_weights.png    — figure
==============================================================================*/

clear all
set more off
set matsize 11000

global cleaned "C:\Users\chb26\OneDrive\Desktop\EME\Dataset\Cleaned"
global output  "C:\Users\chb26\OneDrive\Desktop\EME\Output\Modified"

capture mkdir "$output"
capture log close
log using "${output}\item4b_spline.log", replace text

set scheme s2mono
graph set window fontface "Times New Roman"

timer clear
timer on 99

/*==============================================================================
    STEP 1: LOAD RETURNS
==============================================================================*/

local returns_file "${cleaned}\Shiller_cleaned.csv"

tempfile rets
import delimited "`returns_file'", clear varnames(1)
gen year = floor(date)
keep year realstockreturn
rename realstockreturn real_ret
drop if missing(year) | missing(real_ret)
rename year ret_year
rename real_ret r
sort ret_year
save `rets'

/*==============================================================================
    STEP 2: BUILD THREE SPLINE-BASIS EXPERIENCE VARIABLES
    
    For each (age, year) cell:
      1. Generate the vector of lags k = 1, ..., age-1.
      2. Construct 3 RCS basis functions over the lag k using Stata's
         mkspline ... cubic. Knots placed at 10th/50th/70th/95th percentile
         of (1, ..., 74) which is our maximum age-1.
      3. For each basis j, compute exp_spj = sum_k basis_j(k) * r_{t-k}.
==============================================================================*/

* First, compute the knots based on the full possible lag range.
* Maximum age-1 in our sample is 74, minimum is (25 - 1) = 24.
* Use knots at 10th, 50th, 70th, 95th percentiles of the integer range 1..74:
*   ~= 8, 37, 52, 70.

local k_knot1 = 8
local k_knot2 = 37
local k_knot3 = 52
local k_knot4 = 70

di as text "  RCS knots (4-knot): `k_knot1', `k_knot2', `k_knot3', `k_knot4'"

* Precompute the 3 RCS basis functions on a lag grid 1..74 via mkspline.
* This produces the general RCS form; we'll use the same basis for all
* (age, year) cells, just truncated at (age - 1).
clear
set obs 74
gen lag = _n
mkspline ksp = lag, cubic knots(`k_knot1' `k_knot2' `k_knot3' `k_knot4')
* mkspline with `cubic` creates K-1 basis variables (ksp1, ksp2, ksp3 for K=4 knots)

list lag ksp1 ksp2 ksp3 if lag < 10 | lag > 65, clean noobs

tempfile basis
save `basis'

/*==============================================================================
    STEP 3: BUILD EXPERIENCE VARIABLES BY (age, year) CELL
    
    For each cell:
      - Pull lags 1..(age-1) with their returns from `rets'.
      - Merge basis values on lag.
      - Compute sum(basis_j * r) for each j.
==============================================================================*/

use "${cleaned}\scf_final_grid.dta", clear
capture drop implicate
gen implicate = mod(y1, 10)
capture drop age_sq log_income_sq log_liq_sq married_d post2008
gen age_sq        = age^2
gen log_income_sq = log_income^2
gen log_liq_sq    = log_liq^2
gen married_d     = (married == 1)
gen post2008      = (year >= 2010)

tempfile main
save `main'

use `main', clear
keep age year
duplicates drop
local Ncells = _N
di as text "  Unique (age, year) cells: `Ncells'"

gen exp_sp1 = .
gen exp_sp2 = .
gen exp_sp3 = .

forvalues i = 1/`Ncells' {
    if mod(`i', 50) == 0 di as text "    cell `i' / `Ncells'"
    
    local a_i = age[`i']
    local y_i = year[`i']
    local fy_i = `y_i' - `a_i' + 1
    local ly_i = `y_i' - 1
    
    preserve
        use `rets', clear
        keep if ret_year >= `fy_i' & ret_year <= `ly_i'
        gen lag = `y_i' - ret_year
        keep lag r
        merge 1:1 lag using `basis', keep(match) nogen
        
        quietly gen r_ksp1 = r * ksp1
        quietly gen r_ksp2 = r * ksp2
        quietly gen r_ksp3 = r * ksp3
        
        quietly summ r_ksp1, meanonly
        local sp1_sum = r(sum)
        quietly summ r_ksp2, meanonly
        local sp2_sum = r(sum)
        quietly summ r_ksp3, meanonly
        local sp3_sum = r(sum)
    restore
    
    quietly replace exp_sp1 = `sp1_sum' in `i'
    quietly replace exp_sp2 = `sp2_sum' in `i'
    quietly replace exp_sp3 = `sp3_sum' in `i'
}

keep age year exp_sp1 exp_sp2 exp_sp3
tempfile splinevars
save `splinevars'

use `main', clear
merge m:1 age year using `splinevars', keep(match) nogen

/*==============================================================================
    STEP 4: ESTIMATE THE SPLINE MODEL (implicate 1, three samples)
==============================================================================*/

global controls_part "log_income log_income_sq i.year#c.log_liq i.year#c.log_liq_sq i.age educ_hs educ_somecol educ_college married_d kids kids_sq race_white retired self_employed has_db_pension has_dc_pension i.year"

tempname sp_results
postfile `sp_results' str10 sample b1 se1 b2 se2 b3 se3 ll ///
    using "${output}\item4b_spline_results.dta", replace

local sample_list "pooled pre post"

foreach samp of local sample_list {
    
    if "`samp'" == "pooled" local if_cond "1"
    if "`samp'" == "pre"    local if_cond "post2008 == 0"
    if "`samp'" == "post"   local if_cond "post2008 == 1"
    
    di as text _newline "====================================================="
    di as text "  SAMPLE: `samp'"
    di as text "====================================================="
    
    quietly probit stock_participation exp_sp1 exp_sp2 exp_sp3 ///
        $controls_part if implicate == 1 & `if_cond' [pw=wgt], robust
    
    local b1 = _b[exp_sp1]
    local s1 = _se[exp_sp1]
    local b2 = _b[exp_sp2]
    local s2 = _se[exp_sp2]
    local b3 = _b[exp_sp3]
    local s3 = _se[exp_sp3]
    local ll_sp = e(ll)
    
    di as text "  beta_1 = " %7.3f `b1' " (" %5.3f `s1' ")  t = " %5.2f `b1'/`s1'
    di as text "  beta_2 = " %7.3f `b2' " (" %5.3f `s2' ")  t = " %5.2f `b2'/`s2'
    di as text "  beta_3 = " %7.3f `b3' " (" %5.3f `s3' ")  t = " %5.2f `b3'/`s3'
    di as text "  LL    = " %10.2f `ll_sp'
    
    * Joint Wald test of all three spline coefficients
    quietly test exp_sp1 exp_sp2 exp_sp3
    di as text "  Joint test (all 3 = 0): chi2(" r(df) ") = " %7.2f r(chi2) ///
        "  p = " %5.4f r(p)
    
    post `sp_results' ("`samp'") (`b1') (`s1') (`b2') (`s2') (`b3') (`s3') (`ll_sp')
}

postclose `sp_results'

/*==============================================================================
    STEP 5: CONSTRUCT IMPLIED w_hat(k) FROM COEFFICIENTS
    
    For each sample, compute w_hat(k) = b1 * basis_1(k) + b2 * basis_2(k) + b3 * basis_3(k)
    over k = 1..74. Normalise so that max = 1 for easy visual comparison with
    the M&N power function.
==============================================================================*/

* Rename lag->k in basis file so the merge key matches
use `basis', clear
rename lag k
tempfile basis2
save `basis2'

use "${output}\item4b_spline_results.dta", clear
expand 74
bysort sample: gen k = _n
merge m:1 k using `basis2', keep(match) nogen

gen w_hat = b1 * ksp1 + b2 * ksp2 + b3 * ksp3

/*==============================================================================
    STEP 6: COMPUTE M&N POWER FUNCTION ON SAME GRID
    
    For visual comparison. Use a representative "age" = 50, lag k = 1..49.
    Power weights: w(k, lambda) = (age - k)^lambda / sum
==============================================================================*/

gen w_power_pooled = .
gen w_power_pre    = .
gen w_power_post   = .

* age = 50 means max k = 49. For k > 49, set to missing / zero.
local age_ref = 50

local lam_pool = 1.0
local lam_pre  = 1.2
local lam_post = 0.0

* Compute denominator for each lambda
scalar denom_pooled = 0
scalar denom_pre    = 0
scalar denom_post   = 0
forvalues k = 1/`=`age_ref' - 1' {
    scalar denom_pooled = denom_pooled + (`age_ref' - `k')^`lam_pool'
    scalar denom_pre    = denom_pre    + (`age_ref' - `k')^`lam_pre'
    scalar denom_post   = denom_post   + (`age_ref' - `k')^`lam_post'
}

replace w_power_pooled = ((`age_ref' - k)^`lam_pool') / denom_pooled if k >= 1 & k <= `age_ref' - 1
replace w_power_pre    = ((`age_ref' - k)^`lam_pre' ) / denom_pre    if k >= 1 & k <= `age_ref' - 1
replace w_power_post   = ((`age_ref' - k)^`lam_post') / denom_post   if k >= 1 & k <= `age_ref' - 1

* Normalise w_hat so that mean matches the power function mean over the shared support
* (this makes visual comparison about SHAPE not SCALE)
bysort sample: egen w_hat_sum = total(w_hat) if k <= `age_ref' - 1
replace w_hat = w_hat / w_hat_sum if k <= `age_ref' - 1

keep sample k w_hat w_power_pooled w_power_pre w_power_post
save "${output}\item4b_spline_weights.dta", replace

/*==============================================================================
    STEP 7: PLOT w_hat(k) VS POWER-FUNCTION w(k) BY SAMPLE
==============================================================================*/

use "${output}\item4b_spline_weights.dta", clear
keep if k <= 49

* Plot each sample's w_hat against its corresponding power-function baseline.
* Build three figures, one per sample, then combine.

foreach samp in pooled pre post {
    
    if "`samp'" == "pooled" local lam_ref = 1.0
    if "`samp'" == "pre"    local lam_ref = 1.2
    if "`samp'" == "post"   local lam_ref = 0.0
    
    local w_ref "w_power_`samp'"
    
    preserve
        keep if sample == "`samp'"
        
        twoway (connected w_hat k, ///
                lcolor(navy) mcolor(navy) msymbol(circle) msize(tiny) lwidth(medthick)) ///
               (connected `w_ref' k, ///
                lcolor(cranberry) mcolor(cranberry) msymbol(triangle) msize(tiny) ///
                lwidth(medthick) lpattern(dash)), ///
            title("") ///
            ytitle("Weight (normalised)", size(medsmall)) ///
            xtitle("Lag k (years before survey)", size(medsmall)) ///
            xlabel(1 10 20 30 40 49, labsize(small)) ///
            ylabel(, labsize(small) angle(horizontal) ///
                format(%5.3f) grid glcolor(gs14) glpattern(solid)) ///
            legend(order(1 "Spline estimate" ///
                         2 "M&N power ({&lambda} = `lam_ref')") ///
                rows(1) size(small) region(lcolor(white)) ring(0) position(2)) ///
            note("Notes: Spline-estimated weighting function w_hat(k) compared to M&N power weighting. Sample: `samp'. age = 50.", ///
                 size(vsmall) color(gs6)) ///
            graphregion(color(white) margin(small)) ///
            plotregion(color(white) margin(medsmall)) ///
            saving("${output}\item4b_spline_weights_`samp'", replace)
    restore
}

graph combine ///
    "${output}\item4b_spline_weights_pooled" ///
    "${output}\item4b_spline_weights_pre" ///
    "${output}\item4b_spline_weights_post", ///
    cols(1) ///
    graphregion(color(white) margin(small)) ///
    title("Spline vs Power-Function Weights, by Sample", size(medium))
graph export "${output}\item4b_spline_weights.png", replace width(2400)

timer off 99
quietly timer list 99
di as text _newline "====================================================="
di as text "  ITEM 4b COMPLETE"
di as text "  Total runtime: " %6.1f r(t99) " seconds"
di as text "====================================================="

log close
