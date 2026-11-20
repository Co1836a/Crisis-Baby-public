/*==============================================================================
    BLOCK B: Baseline Grid Search & Main Results
    
    Part 1: Grid search over lambda 0.0-5.0 (implicate 1 only, for speed)
    Part 2: Main regression tables at optimal lambda (all 5 implicates, 
            Rubin's Rules for proper standard errors)
    
    Produces:
    - Grid search results + plots (optimal lambda by model)
    - Table 2: Main results (Participation, Risky Share, Risk Tolerance)
    
    Requires: scf_final_grid.dta (from 3.2)
==============================================================================*/

clear all
set more off

global cleaned "C:\Users\chb26\OneDrive\Desktop\EME\Dataset\Cleaned"
global output  "C:\Users\chb26\OneDrive\Desktop\EME\Output"

capture mkdir "$output"

timer clear
timer on 1

/*==============================================================================
    PROGRAM: Prepare variables needed for regressions
    
    Called after each data load to avoid duplicate variable errors.
    Drops and recreates all derived variables cleanly.
==============================================================================*/

capture program drop prep_variables
program define prep_variables
    
    foreach v in age_sq log_income_sq log_liq_sq married_d risk_tol {
        capture drop `v'
    }
    
    gen age_sq       = age^2
    gen log_income_sq = log_income^2
    gen log_liq_sq   = log_liq^2
    gen married_d    = (married == 1)
    gen risk_tol     = 5 - risk_tolerance
    label var risk_tol "Risk Tolerance (1=Low, 4=High)"
    
end

/*##############################################################################
    PART 1: GRID SEARCH (Implicate 1 only)
##############################################################################*/

use "${cleaned}\scf_final_grid.dta", clear

gen implicate = mod(y1, 10)
keep if implicate == 1

prep_variables

di as text "Grid search observations (implicate 1): " _N

* Controls (no liq x year interactions for speed)
global controls_grid "log_income log_income_sq log_liq log_liq_sq age age_sq educ_hs educ_somecol educ_college married_d kids kids_sq race_white retired self_employed has_db_pension has_dc_pension pct_liq_in_dc i.year"

/*==============================================================================
    Grid Search Loop
==============================================================================*/

tempname results
postfile `results' lambda ll_part r2_share ll_tol ///
    beta_part se_part beta_share se_share beta_tol se_tol ///
    using "${output}\grid_search_results.dta", replace

di as text _newline "=========================================================="
di as text "    GRID SEARCH FOR OPTIMAL LAMBDA (0.0 to 5.0)"
di as text "=========================================================="

forvalues lam_int = 0/50 {
    
    local lam = `lam_int' / 10
    local lam_name = subinstr("`lam'", ".", "_", .)
    
    if mod(`lam_int', 5) == 0 {
        di as text "  lambda = `lam' ..."
    }
    
    quietly probit stock_participation experience_`lam_name' $controls_grid, robust
    local ll_part   = e(ll)
    local beta_part = _b[experience_`lam_name']
    local se_part   = _se[experience_`lam_name']
    
    quietly reg risky_share experience_`lam_name' $controls_grid ///
        if stock_participation == 1, robust
    local r2_share   = e(r2)
    local beta_share = _b[experience_`lam_name']
    local se_share   = _se[experience_`lam_name']
    
    quietly oprobit risk_tol experience_`lam_name' $controls_grid, robust
    local ll_tol   = e(ll)
    local beta_tol = _b[experience_`lam_name']
    local se_tol   = _se[experience_`lam_name']
    
    post `results' (`lam') (`ll_part') (`r2_share') (`ll_tol') ///
        (`beta_part') (`se_part') (`beta_share') (`se_share') (`beta_tol') (`se_tol')
}

postclose `results'

/*==============================================================================
    Find and Display Optimal Lambdas
==============================================================================*/

use "${output}\grid_search_results.dta", clear

gsort -ll_part
local opt_lam_part  = lambda[1]
local opt_beta_part = beta_part[1]
local opt_se_part   = se_part[1]

gsort -r2_share
local opt_lam_share  = lambda[1]
local opt_beta_share = beta_share[1]
local opt_se_share   = se_share[1]

gsort -ll_tol
local opt_lam_tol  = lambda[1]
local opt_beta_tol = beta_tol[1]
local opt_se_tol   = se_tol[1]

di as text _newline "=========================================================="
di as text "    OPTIMAL LAMBDA (Grid Search, Implicate 1)"
di as text "=========================================================="
di as text ""
di as text "  Stock Participation:  lambda = " %3.1f `opt_lam_part'  "  beta = " %6.3f `opt_beta_part'  " (" %5.3f `opt_se_part' ")"
di as text "  Risky Share:          lambda = " %3.1f `opt_lam_share' "  beta = " %6.3f `opt_beta_share' " (" %5.3f `opt_se_share' ")"
di as text "  Risk Tolerance:       lambda = " %3.1f `opt_lam_tol'   "  beta = " %6.3f `opt_beta_tol'   " (" %5.3f `opt_se_tol' ")"
di as text ""
di as text "  M&N (2011) estimates: lambda ~ 1.1 - 1.7"
di as text "=========================================================="

/*==============================================================================
    Grid Search Plots
==============================================================================*/

sort lambda

twoway (connected ll_part lambda, lcolor(blue) mcolor(blue) msymbol(circle) msize(small)), ///
    title("Stock Participation: Log-Likelihood by Lambda") ///
    subtitle("Optimal {&lambda} = `opt_lam_part'") ///
    ytitle("Log-Likelihood") xtitle("Lambda ({&lambda})") ///
    xline(`opt_lam_part', lcolor(red) lpattern(dash)) ///
    xlabel(0(0.5)5) ylabel(, format(%10.0f))
graph export "${output}\grid_ll_participation.png", replace width(1200)

twoway (connected r2_share lambda, lcolor(green%80) mcolor(green%80) msymbol(circle) msize(small)), ///
    title("Risky Share: R-squared by Lambda") ///
    subtitle("Optimal {&lambda} = `opt_lam_share'") ///
    ytitle("R-squared") xtitle("Lambda ({&lambda})") ///
    xline(`opt_lam_share', lcolor(red) lpattern(dash)) ///
    xlabel(0(0.5)5) ylabel(, format(%6.4f))
graph export "${output}\grid_r2_riskyshare.png", replace width(1200)

twoway (connected ll_tol lambda, lcolor(orange) mcolor(orange) msymbol(circle) msize(small)), ///
    title("Risk Tolerance: Log-Likelihood by Lambda") ///
    subtitle("Optimal {&lambda} = `opt_lam_tol'") ///
    ytitle("Log-Likelihood") xtitle("Lambda ({&lambda})") ///
    xline(`opt_lam_tol', lcolor(red) lpattern(dash)) ///
    xlabel(0(0.5)5) ylabel(, format(%10.0f))
graph export "${output}\grid_ll_risktolerance.png", replace width(1200)

twoway (connected beta_part lambda, lcolor(blue) msymbol(circle) msize(vsmall)) ///
       (connected beta_share lambda, lcolor(green%80) msymbol(square) msize(vsmall)) ///
       (connected beta_tol lambda, lcolor(orange) msymbol(triangle) msize(vsmall)), ///
    title("Experience Coefficient ({&beta}) by Lambda") ///
    ytitle("Coefficient") xtitle("Lambda ({&lambda})") ///
    xlabel(0(0.5)5) ///
    legend(order(1 "Participation (Probit)" 2 "Risky Share (OLS)" ///
                 3 "Risk Tolerance (O-Probit)") rows(1) size(small))
graph export "${output}\grid_betas_all.png", replace width(1200)

export delimited using "${output}\grid_search_results.csv", replace


