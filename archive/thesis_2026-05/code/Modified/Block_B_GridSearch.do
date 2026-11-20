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
global output  "C:\Users\chb26\OneDrive\Desktop\EME\Output\Modified"

capture mkdir "$output"

capture log close
log using "${output}\block_b.log", replace text

timer clear
timer on 1

/*==============================================================================
    GRAPH SCHEME: QJE-style
==============================================================================*/

set scheme s2mono
graph set window fontface "Times New Roman"



/*##############################################################################
    PART 1: GRID SEARCH (Implicate 1 only)
##############################################################################*/

use "${cleaned}\scf_final_grid.dta", clear

capture drop implicate
gen implicate = mod(y1, 10)
keep if implicate == 1

capture drop age_sq
capture drop log_income_sq
capture drop log_liq_sq
capture drop married_d

gen age_sq       = age^2
gen log_income_sq = log_income^2
gen log_liq_sq   = log_liq^2
gen married_d    = (married == 1)
gen risk_tol     = 5 - risk_tolerance
label var risk_tol "Risk Tolerance (1=Low, 4=High)"

di as text "Grid search observations (implicate 1): " _N

* Controls (no liq x year interactions for speed)
global controls_grid_part "log_income log_income_sq i.year#c.log_liq i.year#c.log_liq_sq i.age educ_hs educ_somecol educ_college married_d kids kids_sq race_white retired self_employed has_db_pension has_dc_pension i.year"

global controls_grid_full "log_income log_income_sq i.year#c.log_liq i.year#c.log_liq_sq i.age educ_hs educ_somecol educ_college married_d kids kids_sq race_white retired self_employed has_db_pension has_dc_pension pct_liq_in_dc i.year"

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
    
    quietly probit stock_participation experience_`lam_name' ///
        $controls_grid_part [pw=wgt], robust
    local ll_part   = e(ll)
    local beta_part = _b[experience_`lam_name']
    local se_part   = _se[experience_`lam_name']
    
    quietly reg risky_share experience_`lam_name' ///
        $controls_grid_full if stock_participation == 1 [pw=wgt], robust
    local r2_share   = e(r2)
    local beta_share = _b[experience_`lam_name']
    local se_share   = _se[experience_`lam_name']
    
    quietly oprobit risk_tol experience_`lam_name' ///
        $controls_grid_full [pw=wgt], robust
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
    Grid Search Plots — QJE Style
==============================================================================*/

sort lambda

* --- Figure 3: Participation log-likelihood by lambda ---
twoway (connected ll_part lambda, ///
        lcolor(navy) mcolor(navy) msymbol(circle) msize(small) lwidth(medthin)), ///
    title("") ///
    ytitle("Log-likelihood", size(medsmall)) ///
    xtitle("Weighting parameter ({&lambda})", size(medsmall)) ///
    xline(`opt_lam_part', lcolor(cranberry) lpattern(dash) lwidth(thin)) ///
    xlabel(0(0.5)5, labsize(small)) ///
    ylabel(, format(%10.0f) labsize(small) angle(horizontal) ///
        grid glcolor(gs14) glpattern(solid)) ///
    text(`=ll_part[1]+1' `=`opt_lam_part'+0.3' ///
        "Optimal {&lambda} = `opt_lam_part'", size(vsmall) color(cranberry)) ///
    graphregion(color(white) margin(small)) ///
    plotregion(color(white) margin(medsmall))
graph export "${output}\grid_ll_participation.png", replace width(1800)

/*   note("Notes: Stock market participation (probit). Grid search over {&lambda} {&isin} [0, 5], step = 0.1." ///
         "Sample: SCF 1989{&ndash}2019, implicate 1. N = " _N ".", ///
         size(vsmall) color(gs6)) ///  */

* --- Risky share R-squared (supplementary) ---
twoway (connected r2_share lambda, ///
        lcolor(navy) mcolor(navy) msymbol(circle) msize(small) lwidth(medthin)), ///
    title("") ///
    ytitle("R{superscript:2}", size(medsmall)) ///
    xtitle("Weighting parameter ({&lambda})", size(medsmall)) ///
    xline(`opt_lam_share', lcolor(cranberry) lpattern(dash) lwidth(thin)) ///
    xlabel(0(0.5)5, labsize(small)) ///
    ylabel(0.28175(0.00005)0.28200, format(%7.5f) labsize(small) angle(horizontal) ///
		grid glcolor(gs14) glpattern(solid)) ///
    graphregion(color(white) margin(small)) ///
    plotregion(color(white) margin(medsmall))
graph export "${output}\grid_r2_riskyshare.png", replace width(1800)

/*    note("Notes: Risky share (OLS, conditional on participation). Grid search over {&lambda} {&isin} [0, 5]." ///
         "Sample: stock market participants, implicate 1.", ///
         size(vsmall) color(gs6)) /// */

* --- Risk tolerance log-likelihood (supplementary) ---
twoway (connected ll_tol lambda, ///
        lcolor(navy) mcolor(navy) msymbol(circle) msize(small) lwidth(medthin)), ///
    title("") ///
    ytitle("Log-likelihood", size(medsmall)) ///
    xtitle("Weighting parameter ({&lambda})", size(medsmall)) ///
    xline(`opt_lam_tol', lcolor(cranberry) lpattern(dash) lwidth(thin)) ///
    xlabel(0(0.5)5, labsize(small)) ///
    ylabel(, format(%10.0f) labsize(small) angle(horizontal) ///
        grid glcolor(gs14) glpattern(solid)) ///
    graphregion(color(white) margin(small)) ///
    plotregion(color(white) margin(medsmall))
graph export "${output}\grid_ll_risktolerance.png", replace width(1800)

/*    note("Notes: Risk tolerance (ordered probit). Grid search over {&lambda} {&isin} [0, 5]." ///
         "Sample: SCF 1989{&ndash}2019, implicate 1.", ///
         size(vsmall) color(gs6)) /// */
		 
* --- Figure 4: All betas by lambda ---
twoway (connected beta_part lambda, ///
        lcolor(navy) mcolor(navy) msymbol(circle) msize(vsmall) lwidth(medthin)) ///
       (connected beta_share lambda, ///
        lcolor(forest_green) mcolor(forest_green) msymbol(triangle) ///
        msize(vsmall) lwidth(medthin)) ///
       (connected beta_tol lambda, ///
        lcolor(cranberry) mcolor(cranberry) msymbol(square) ///
        msize(vsmall) lwidth(medthin)), ///
    title("") ///
    ytitle("Coefficient on experienced return ({&beta})", size(medsmall)) ///
    xtitle("Weighting parameter ({&lambda})", size(medsmall)) ///
    xlabel(0(0.5)5, labsize(small)) ///
	ylabel(-2(2)10, labsize(small) angle(horizontal) ///
		grid glcolor(gs14) glpattern(solid)) ///
    yline(0, lcolor(gs10) lpattern(dot) lwidth(thin)) ///
    legend(order(1 "Stock participation (probit)" ///
                 2 "Risky share (OLS)" ///
                 3 "Risk tolerance (ordered probit)") ///
        rows(1) size(vsmall) region(lcolor(white)) ring(0) position(1)) ///
    graphregion(color(white) margin(small)) ///
    plotregion(color(white) margin(medsmall))
graph export "${output}\grid_betas_all.png", replace width(1800)
/*     note("Notes: Coefficients from separate regressions at each {&lambda}. Implicate 1, robust SE." ///
         "All specifications include year FE and the full set of demographic and financial controls.", ///
         size(vsmall) color(gs6)) /// */
export delimited using "${output}\grid_search_results.csv", replace

log close

