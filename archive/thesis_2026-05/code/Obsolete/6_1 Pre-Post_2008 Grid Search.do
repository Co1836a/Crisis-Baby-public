/* -------------------------------------------------------------------------
   PROJECT: Depression Babies Replication
   FILE:    07a_grid_search_by_period.do
   PURPOSE: Separate grid search for Pre-2008 and Post-2008 to find
            period-specific optimal lambda values
   ------------------------------------------------------------------------- */

clear all
set more off

global cleaned "C:\Users\chb26\OneDrive\Desktop\EME\Dataset\Cleaned"
global output "C:\Users\chb26\OneDrive\Desktop\EME\Output"

capture mkdir "$output"

timer clear
timer on 1

* Use the grid dataset (has all experience variables pre-calculated)
use "${cleaned}\scf_final_grid.dta", clear

* Keep first implicate only
gen implicate = mod(y1, 10)
keep if implicate == 1
drop implicate

di as text "Total observations: " _N

/* =========================================================================
   STEP 1: PREPARE DATA
   ========================================================================= */

* Create control variables
gen age_sq = age^2
gen married_d = (married == 1)
gen has_kids = (kids > 0)
gen retired = (lf != 1)
gen risk_tol_rev = 5 - risk_tolerance

* Define controls
global controls "log_income log_liq age age_sq educ_hs educ_somecol educ_college married_d has_kids race_white retired i.year"

* Check sample sizes
di as text _newline "=== SAMPLE SIZES ==="
count if year <= 2007
local n_pre = r(N)
count if year >= 2010
local n_post = r(N)
di as text "Pre-2008 (1989-2007): `n_pre'"
di as text "Post-2008 (2010-2019): `n_post'"

/* =========================================================================
   STEP 2: GRID SEARCH - PRE-2008 (1989-2007)
   ========================================================================= */

di as text _newline "=========================================================="
di as text "     GRID SEARCH: PRE-CRISIS PERIOD (1989-2007)"
di as text "=========================================================="

tempname results_pre
postfile `results_pre' lambda ll_part r2_share ll_tol beta_part beta_share beta_tol ///
    using "${output}\grid_pre2008.dta", replace

forvalues lam_int = 0/50 {
    
    local lam = `lam_int' / 10
    local lam_name = subinstr("`lam'", ".", "_", .)
    
    if mod(`lam_int', 10) == 0 {
        di as text "Pre-2008: Testing lambda = `lam' ..."
    }
    
    * Participation (Probit)
    quietly probit stock_participation experience_`lam_name' $controls if year <= 2007, robust
    local ll_part = e(ll)
    local beta_part = _b[experience_`lam_name']
    
    * Risky Share (OLS on participants)
    quietly reg risky_share experience_`lam_name' $controls if year <= 2007 & stock_participation == 1, robust
    local r2_share = e(r2)
    local beta_share = _b[experience_`lam_name']
    
    * Risk Tolerance (Ordered Probit)
    quietly oprobit risk_tol_rev experience_`lam_name' $controls if year <= 2007, robust
    local ll_tol = e(ll)
    local beta_tol = _b[experience_`lam_name']
    
    post `results_pre' (`lam') (`ll_part') (`r2_share') (`ll_tol') (`beta_part') (`beta_share') (`beta_tol')
}

postclose `results_pre'

/* =========================================================================
   STEP 3: GRID SEARCH - POST-2008 (2010-2019)
   ========================================================================= */

di as text _newline "=========================================================="
di as text "     GRID SEARCH: POST-CRISIS PERIOD (2010-2019)"
di as text "=========================================================="

tempname results_post
postfile `results_post' lambda ll_part r2_share ll_tol beta_part beta_share beta_tol ///
    using "${output}\grid_post2008.dta", replace

forvalues lam_int = 0/50 {
    
    local lam = `lam_int' / 10
    local lam_name = subinstr("`lam'", ".", "_", .)
    
    if mod(`lam_int', 10) == 0 {
        di as text "Post-2008: Testing lambda = `lam' ..."
    }
    
    * Participation (Probit)
    quietly probit stock_participation experience_`lam_name' $controls if year >= 2010, robust
    local ll_part = e(ll)
    local beta_part = _b[experience_`lam_name']
    
    * Risky Share (OLS on participants)
    quietly reg risky_share experience_`lam_name' $controls if year >= 2010 & stock_participation == 1, robust
    local r2_share = e(r2)
    local beta_share = _b[experience_`lam_name']
    
    * Risk Tolerance (Ordered Probit)
    quietly oprobit risk_tol_rev experience_`lam_name' $controls if year >= 2010, robust
    local ll_tol = e(ll)
    local beta_tol = _b[experience_`lam_name']
    
    post `results_post' (`lam') (`ll_part') (`r2_share') (`ll_tol') (`beta_part') (`beta_share') (`beta_tol')
}

postclose `results_post'

/* =========================================================================
   STEP 4: FIND OPTIMAL LAMBDAS FOR EACH PERIOD
   ========================================================================= */

di as text _newline "=========================================================="
di as text "                 OPTIMAL LAMBDA COMPARISON"
di as text "=========================================================="

* --- PRE-2008 ---
use "${output}\grid_pre2008.dta", clear

gsort -ll_part
local pre_lam_part = lambda[1]
local pre_ll_part = ll_part[1]
local pre_beta_part = beta_part[1]

gsort -r2_share
local pre_lam_share = lambda[1]
local pre_r2_share = r2_share[1]
local pre_beta_share = beta_share[1]

gsort -ll_tol
local pre_lam_tol = lambda[1]
local pre_ll_tol = ll_tol[1]
local pre_beta_tol = beta_tol[1]

* --- POST-2008 ---
use "${output}\grid_post2008.dta", clear

gsort -ll_part
local post_lam_part = lambda[1]
local post_ll_part = ll_part[1]
local post_beta_part = beta_part[1]

gsort -r2_share
local post_lam_share = lambda[1]
local post_r2_share = r2_share[1]
local post_beta_share = beta_share[1]

gsort -ll_tol
local post_lam_tol = lambda[1]
local post_ll_tol = ll_tol[1]
local post_beta_tol = beta_tol[1]

* --- DISPLAY COMPARISON ---
di as text _newline "======================================================================"
di as text "                    OPTIMAL LAMBDA BY PERIOD"
di as text "======================================================================"
di as text ""
di as text "Model                  | Pre-2008 (λ)  | Post-2008 (λ) | Change"
di as text "-----------------------------------------------------------------------"

local change_part = `post_lam_part' - `pre_lam_part'
local change_share = `post_lam_share' - `pre_lam_share'
local change_tol = `post_lam_tol' - `pre_lam_tol'

di as text "Stock Participation    |     " %4.1f `pre_lam_part' "       |     " %4.1f `post_lam_part' "       |  " %4.1f `change_part'
di as text "Risky Share            |     " %4.1f `pre_lam_share' "       |     " %4.1f `post_lam_share' "       |  " %4.1f `change_share'
di as text "Risk Tolerance         |     " %4.1f `pre_lam_tol' "       |     " %4.1f `post_lam_tol' "       |  " %4.1f `change_tol'
di as text "-----------------------------------------------------------------------"
di as text ""
di as text "INTERPRETATION:"
di as text "  If Post λ > Pre λ → Memory has SHORTENED (stronger recency bias)"
di as text "  If Post λ < Pre λ → Memory has LENGTHENED (more weight on distant past)"
di as text "  M&N (1964-2004) found λ ≈ 1.0-1.5"
di as text ""

di as text "======================================================================"
di as text "              COEFFICIENT (β) AT OPTIMAL LAMBDA"
di as text "======================================================================"
di as text ""
di as text "Model                  | Pre-2008 (β)  | Post-2008 (β) | Change"
di as text "-----------------------------------------------------------------------"

local change_beta_part = `post_beta_part' - `pre_beta_part'
local change_beta_share = `post_beta_share' - `pre_beta_share'
local change_beta_tol = `post_beta_tol' - `pre_beta_tol'

di as text "Stock Participation    |    " %5.2f `pre_beta_part' "       |    " %5.2f `post_beta_part' "       |  " %5.2f `change_beta_part'
di as text "Risky Share            |    " %5.2f `pre_beta_share' "       |    " %5.2f `post_beta_share' "       |  " %5.2f `change_beta_share'
di as text "Risk Tolerance         |    " %5.2f `pre_beta_tol' "       |    " %5.2f `post_beta_tol' "       |  " %5.2f `change_beta_tol'
di as text "-----------------------------------------------------------------------"

/* =========================================================================
   STEP 5: GENERATE COMPARISON PLOTS
   ========================================================================= */

* Merge the two datasets for plotting
use "${output}\grid_pre2008.dta", clear
rename ll_part ll_part_pre
rename r2_share r2_share_pre
rename ll_tol ll_tol_pre
rename beta_part beta_part_pre
rename beta_share beta_share_pre
rename beta_tol beta_tol_pre

merge 1:1 lambda using "${output}\grid_post2008.dta", nogen
rename ll_part ll_part_post
rename r2_share r2_share_post
rename ll_tol ll_tol_post
rename beta_part beta_part_post
rename beta_share beta_share_post
rename beta_tol beta_tol_post

* Plot 1: Participation Log-Likelihood
twoway (connected ll_part_pre lambda, lcolor(blue) mcolor(blue) msymbol(circle) msize(small)) ///
       (connected ll_part_post lambda, lcolor(red) mcolor(red) msymbol(square) msize(small)), ///
    title("Stock Participation: Log-Likelihood by Lambda") ///
    subtitle("Pre-2008 vs Post-2008") ///
    ytitle("Log-Likelihood") xtitle("Lambda (λ)") ///
    xline(`pre_lam_part', lcolor(blue) lpattern(dash)) ///
    xline(`post_lam_part', lcolor(red) lpattern(dash)) ///
    xlabel(0(0.5)5) ///
    legend(order(1 "Pre-2008 (λ*=`pre_lam_part')" 2 "Post-2008 (λ*=`post_lam_part')") rows(1))
graph export "${output}\grid_compare_participation.png", replace

* Plot 2: Risky Share R-squared
twoway (connected r2_share_pre lambda, lcolor(blue) mcolor(blue) msymbol(circle) msize(small)) ///
       (connected r2_share_post lambda, lcolor(red) mcolor(red) msymbol(square) msize(small)), ///
    title("Risky Share: R-squared by Lambda") ///
    subtitle("Pre-2008 vs Post-2008") ///
    ytitle("R-squared") xtitle("Lambda (λ)") ///
    xline(`pre_lam_share', lcolor(blue) lpattern(dash)) ///
    xline(`post_lam_share', lcolor(red) lpattern(dash)) ///
    xlabel(0(0.5)5) ///
    legend(order(1 "Pre-2008 (λ*=`pre_lam_share')" 2 "Post-2008 (λ*=`post_lam_share')") rows(1))
graph export "${output}\grid_compare_risky_share.png", replace

* Plot 3: Risk Tolerance Log-Likelihood
twoway (connected ll_tol_pre lambda, lcolor(blue) mcolor(blue) msymbol(circle) msize(small)) ///
       (connected ll_tol_post lambda, lcolor(red) mcolor(red) msymbol(square) msize(small)), ///
    title("Risk Tolerance: Log-Likelihood by Lambda") ///
    subtitle("Pre-2008 vs Post-2008") ///
    ytitle("Log-Likelihood") xtitle("Lambda (λ)") ///
    xline(`pre_lam_tol', lcolor(blue) lpattern(dash)) ///
    xline(`post_lam_tol', lcolor(red) lpattern(dash)) ///
    xlabel(0(0.5)5) ///
    legend(order(1 "Pre-2008 (λ*=`pre_lam_tol')" 2 "Post-2008 (λ*=`post_lam_tol')") rows(1))
graph export "${output}\grid_compare_risk_tolerance.png", replace

* Plot 4: Beta coefficients comparison
twoway (connected beta_part_pre lambda, lcolor(blue) mcolor(blue) msymbol(circle) msize(small)) ///
       (connected beta_part_post lambda, lcolor(red) mcolor(red) msymbol(square) msize(small)), ///
    title("Experience Coefficient (β) by Lambda: Participation") ///
    subtitle("Pre-2008 vs Post-2008") ///
    ytitle("Coefficient") xtitle("Lambda (λ)") ///
    xlabel(0(0.5)5) ///
    legend(order(1 "Pre-2008" 2 "Post-2008") rows(1))
graph export "${output}\grid_compare_beta_participation.png", replace

* Save combined data
save "${output}\grid_comparison.dta", replace
export delimited using "${output}\grid_comparison.csv", replace

/* =========================================================================
   STEP 6: SUMMARY
   ========================================================================= */

timer off 1
timer list 1

di as text _newline "=========================================================="
di as text "                    FILES SAVED"
di as text "=========================================================="
di as text "Pre-2008 grid:   ${output}\grid_pre2008.dta"
di as text "Post-2008 grid:  ${output}\grid_post2008.dta"
di as text "Combined:        ${output}\grid_comparison.dta"
di as text "CSV:             ${output}\grid_comparison.csv"
di as text "Plots:           ${output}\grid_compare_*.png"
di as text "=========================================================="
di as text ""
di as text "NEXT STEP: Run 07b_structural_break_regression.do"
di as text "           using the period-specific optimal lambdas"
di as text "=========================================================="