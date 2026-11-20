/* -------------------------------------------------------------------------
   PROJECT: Depression Babies Replication
   FILE:    05_lambda_grid_search.do
   PURPOSE: Find optimal lambda via grid search using pre-calculated experience
   NOTE:    Requires scf_final_grid.dta (run 04b first)
   ------------------------------------------------------------------------- */

clear all
set more off

global cleaned "C:\Users\chb26\OneDrive\Desktop\EME\Dataset\Cleaned"
global output "C:\Users\chb26\OneDrive\Desktop\EME\Output"

capture mkdir "$output"

timer clear
timer on 1

* Load data with all experience variables pre-calculated
use "${cleaned}\scf_final_grid.dta", clear

* Keep first implicate only
gen implicate = mod(y1, 10)
keep if implicate == 1
drop implicate

di as text "Observations (first implicate): " _N

/* =========================================================================
   STEP 1: PREPARE CONTROLS
   ========================================================================= */

gen age_sq = age^2
gen married_d = (married == 1)
gen has_kids = (kids > 0)
capture gen retired = (lf != 1)

* Risk tolerance reversed (higher = more tolerant)
gen risk_tol_rev = 5 - risk_tolerance

* Define controls
global controls "log_income log_liq age age_sq educ_hs educ_somecol educ_college married_d has_kids race_white retired i.year"

/* =========================================================================
   STEP 2: GRID SEARCH
   ========================================================================= */

* Create file to store results
tempname results
postfile `results' lambda ll_part r2_share ll_tol beta_part se_part beta_share se_share beta_tol se_tol ///
    using "${output}\lambda_grid_results.dta", replace

di as text _newline "=========================================================="
di as text "        GRID SEARCH FOR OPTIMAL LAMBDA (0.0 to 5.0)"
di as text "=========================================================="
di as text ""

* Loop over lambda from 0 to 50 (representing 0.0 to 5.0)
forvalues lam_int = 0/50 {
    
    * Convert to actual lambda and variable name
    local lam = `lam_int' / 10
    local lam_name = subinstr("`lam'", ".", "_", .)
    
    * Progress indicator (every 0.5)
    if mod(`lam_int', 5) == 0 {
        di as text "Testing lambda = `lam' ..."
    }
    
    * ------------------------------------------------------------------
    * Model 1: Stock Participation (Probit)
    * ------------------------------------------------------------------
    
    quietly probit stock_participation experience_`lam_name' $controls, robust
    local ll_part = e(ll)
    local beta_part = _b[experience_`lam_name']
    local se_part = _se[experience_`lam_name']
    
    * ------------------------------------------------------------------
    * Model 2: Risky Share (OLS on participants)
    * ------------------------------------------------------------------
    
    quietly reg risky_share experience_`lam_name' $controls if stock_participation == 1, robust
    local r2_share = e(r2)
    local beta_share = _b[experience_`lam_name']
    local se_share = _se[experience_`lam_name']
    
    * ------------------------------------------------------------------
    * Model 3: Risk Tolerance (Ordered Probit)
    * ------------------------------------------------------------------
    
    quietly oprobit risk_tol_rev experience_`lam_name' $controls, robust
    local ll_tol = e(ll)
    local beta_tol = _b[experience_`lam_name']
    local se_tol = _se[experience_`lam_name']
    
    * ------------------------------------------------------------------
    * Store Results
    * ------------------------------------------------------------------
    
    post `results' (`lam') (`ll_part') (`r2_share') (`ll_tol') ///
                   (`beta_part') (`se_part') (`beta_share') (`se_share') (`beta_tol') (`se_tol')
}

postclose `results'

/* =========================================================================
   STEP 3: FIND OPTIMAL LAMBDA
   ========================================================================= */

use "${output}\lambda_grid_results.dta", clear

di as text _newline "=========================================================="
di as text "                    RESULTS"
di as text "=========================================================="

* Find optimal lambda for each model
* Participation: Maximum Log-Likelihood
gsort -ll_part
local opt_lam_part = lambda[1]
local opt_ll_part = ll_part[1]
local opt_beta_part = beta_part[1]
local opt_se_part = se_part[1]

* Risky Share: Maximum R-squared
gsort -r2_share
local opt_lam_share = lambda[1]
local opt_r2_share = r2_share[1]
local opt_beta_share = beta_share[1]
local opt_se_share = se_share[1]

* Risk Tolerance: Maximum Log-Likelihood
gsort -ll_tol
local opt_lam_tol = lambda[1]
local opt_ll_tol = ll_tol[1]
local opt_beta_tol = beta_tol[1]
local opt_se_tol = se_tol[1]

di as text ""
di as text "OPTIMAL LAMBDA VALUES:"
di as text "--------------------------------------------------------------"
di as text "Model                    Optimal λ    Fit Stat    β (SE)"
di as text "--------------------------------------------------------------"
di as text "Stock Participation      " %4.1f `opt_lam_part' "         LL=" %10.1f `opt_ll_part' "   " %5.2f `opt_beta_part' " (" %4.2f `opt_se_part' ")"
di as text "Risky Share              " %4.1f `opt_lam_share' "         R²=" %7.4f `opt_r2_share' "   " %5.2f `opt_beta_share' " (" %4.2f `opt_se_share' ")"
di as text "Risk Tolerance           " %4.1f `opt_lam_tol' "         LL=" %10.1f `opt_ll_tol' "   " %5.2f `opt_beta_tol' " (" %4.2f `opt_se_tol' ")"
di as text "--------------------------------------------------------------"
di as text ""
di as text "M&N (2011) found: λ ≈ 1.0 - 1.5 across models"

/* =========================================================================
   STEP 4: GENERATE PLOTS
   ========================================================================= */

sort lambda

* Plot 1: Log-Likelihood for Participation
twoway (connected ll_part lambda, lcolor(blue) mcolor(blue) msymbol(circle) msize(small)), ///
    title("Stock Participation: Log-Likelihood by Lambda") ///
    subtitle("Optimal λ = `opt_lam_part'") ///
    ytitle("Log-Likelihood") xtitle("Lambda (λ)") ///
    xline(`opt_lam_part', lcolor(red) lpattern(dash)) ///
    xlabel(0(0.5)5) ///
    ylabel(, format(%10.0f))
graph export "${output}\grid_participation_ll.png", replace

* Plot 2: R-squared for Risky Share
twoway (connected r2_share lambda, lcolor(green) mcolor(green) msymbol(circle) msize(small)), ///
    title("Risky Share: R-squared by Lambda") ///
    subtitle("Optimal λ = `opt_lam_share'") ///
    ytitle("R-squared") xtitle("Lambda (λ)") ///
    xline(`opt_lam_share', lcolor(red) lpattern(dash)) ///
    xlabel(0(0.5)5) ///
    ylabel(, format(%6.4f))
graph export "${output}\grid_risky_share_r2.png", replace

* Plot 3: Log-Likelihood for Risk Tolerance
twoway (connected ll_tol lambda, lcolor(orange) mcolor(orange) msymbol(circle) msize(small)), ///
    title("Risk Tolerance: Log-Likelihood by Lambda") ///
    subtitle("Optimal λ = `opt_lam_tol'") ///
    ytitle("Log-Likelihood") xtitle("Lambda (λ)") ///
    xline(`opt_lam_tol', lcolor(red) lpattern(dash)) ///
    xlabel(0(0.5)5) ///
    ylabel(, format(%10.0f))
graph export "${output}\grid_risk_tolerance_ll.png", replace

* Plot 4: Beta coefficients across all models
twoway (connected beta_part lambda, lcolor(blue) mcolor(blue) msymbol(circle) msize(small)) ///
       (connected beta_share lambda, lcolor(green) mcolor(green) msymbol(square) msize(small)) ///
       (connected beta_tol lambda, lcolor(orange) mcolor(orange) msymbol(triangle) msize(small)), ///
    title("Experience Coefficient (β) by Lambda") ///
    ytitle("Coefficient") xtitle("Lambda (λ)") ///
    xlabel(0(0.5)5) ///
    legend(order(1 "Participation (Probit)" 2 "Risky Share (OLS)" 3 "Risk Tolerance (O-Probit)") rows(1) size(small))
graph export "${output}\grid_coefficients.png", replace

* Plot 5: Combined fit statistics (normalized for comparison)
egen ll_part_std = std(ll_part)
egen r2_share_std = std(r2_share)
egen ll_tol_std = std(ll_tol)

twoway (connected ll_part_std lambda, lcolor(blue) mcolor(blue) msymbol(circle) msize(small)) ///
       (connected r2_share_std lambda, lcolor(green) mcolor(green) msymbol(square) msize(small)) ///
       (connected ll_tol_std lambda, lcolor(orange) mcolor(orange) msymbol(triangle) msize(small)), ///
    title("Model Fit by Lambda (Standardized)") ///
    ytitle("Standardized Fit Statistic") xtitle("Lambda (λ)") ///
    xlabel(0(0.5)5) ///
    legend(order(1 "Participation" 2 "Risky Share" 3 "Risk Tolerance") rows(1) size(small)) ///
    note("Higher = better fit. Each series standardized to mean 0, SD 1.")
graph export "${output}\grid_fit_combined.png", replace

/* =========================================================================
   STEP 5: SAVE RESULTS
   ========================================================================= */

drop ll_part_std r2_share_std ll_tol_std
export delimited using "${output}\lambda_grid_results.csv", replace

* Display full table
di as text _newline "Full Results Table:"
list lambda ll_part r2_share ll_tol beta_part beta_share beta_tol, clean

timer off 1
timer list 1

di as text _newline "=========================================================="
di as text "                    FILES SAVED"
di as text "=========================================================="
di as text "Data:    ${output}\lambda_grid_results.dta"
di as text "CSV:     ${output}\lambda_grid_results.csv"
di as text "Plots:   ${output}\grid_*.png"
di as text "=========================================================="