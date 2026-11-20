/*==============================================================================
    ITEM 5: Lambda Heterogeneity Analysis
    
    Examines whether the memory-weighting parameter lambda varies systematically
    across:
      (A) ROLLING 3-WAVE WINDOWS — tracks secular evolution of lambda
          Produces a time series of lambda* from {1989,92,95} to {2013,16,19}
      (B) BIRTH-COHORT SPLITS — Silent / Boomer / Gen X / Millennial
          Tests whether different generations have different memory functions
      (C) WEALTH-QUARTILE SPLITS — bottom, lower-middle, upper-middle, top
          Tests whether financial sophistication moderates the experience effect
      (D) EDUCATION-LEVEL SPLITS — <HS, HS, Some Coll, College+
          Tests whether financial literacy moderates the experience effect
    
    For each subsample, runs the full 51-point grid search on implicate 1 to
    find lambda*, then at that optimum computes Rubin's Rules beta across
    all 5 implicates.
    
    RUNTIME ESTIMATE: ~1.5-3 hours on a modern laptop.
    
    Requires: scf_final_grid.dta with pre-computed experience_X_X variables.
    
    Produces:
      item5_lambda_by_window.dta     — rolling-window lambda*
      item5_lambda_by_cohort.dta     — cohort lambda*
      item5_lambda_by_wealth.dta     — wealth-quartile lambda*
      item5_lambda_by_education.dta  — education-level lambda*
      item5_lambda_heterogeneity.csv — combined summary for thesis
      
      Plus: four figures exported as PNG.
==============================================================================*/

clear all
set more off
set matsize 11000

global cleaned "C:\Users\chb26\OneDrive\Desktop\EME\Dataset\Cleaned"
global output  "C:\Users\chb26\OneDrive\Desktop\EME\Output\Modified"

capture mkdir "$output"
capture log close
log using "${output}\item5_heterogeneity.log", replace text

timer clear
timer on 99

set scheme s2mono
graph set window fontface "Times New Roman"

/*==============================================================================
    LOAD DATA AND BUILD COHORT/QUARTILE VARIABLES
==============================================================================*/

use "${cleaned}\scf_final_grid.dta", clear

capture drop implicate
gen implicate = mod(y1, 10)

capture drop age_sq log_income_sq log_liq_sq married_d
gen age_sq        = age^2
gen log_income_sq = log_income^2
gen log_liq_sq    = log_liq^2
gen married_d     = (married == 1)

* --- Birth cohort (Silent / Boomer / Gen X / Millennial) ---
gen birth_year = year - age
capture drop cohort
gen cohort = .
replace cohort = 1 if birth_year <= 1945               // Silent (pre-1945)
replace cohort = 2 if birth_year >= 1946 & birth_year <= 1964  // Boomer
replace cohort = 3 if birth_year >= 1965 & birth_year <= 1980  // Gen X
replace cohort = 4 if birth_year >= 1981 & birth_year <= 1996  // Millennial
label define coh 1 "Silent (<=1945)" 2 "Boomer (1946-64)" 3 "Gen X (1965-80)" 4 "Millennial (1981-96)"
label values cohort coh

* --- Wealth quartiles (by implicate-1 within-year distribution) ---
* Use log liquid assets for the split because that is the main wealth control
capture drop wealth_q
gen wealth_q = .
forvalues y_val = 1989(3)2019 {
    capture xtile tempq = log_liq if year == `y_val' & implicate == 1 [aw=wgt], n(4)
    if _rc == 0 {
        quietly replace wealth_q = tempq if year == `y_val' & implicate == 1
        capture drop tempq
    }
}
* Propagate the implicate-1 quartile to all other implicates for the same hhid
gen hhid = floor(y1 / 10)
bysort hhid (implicate): replace wealth_q = wealth_q[1]
drop hhid

label define wq 1 "Q1 (bottom)" 2 "Q2" 3 "Q3" 4 "Q4 (top)"
label values wealth_q wq

* --- Education level (already in dataset: educ_hs, educ_somecol, educ_college) ---
capture drop educ_level
gen educ_level = 1                                  // Less than HS
replace educ_level = 2 if educ_hs == 1              // HS
replace educ_level = 3 if educ_somecol == 1         // Some college
replace educ_level = 4 if educ_college == 1         // College+
label define el 1 "<High School" 2 "High School" 3 "Some College" 4 "College+"
label values educ_level el

tab cohort
tab wealth_q
tab educ_level

/*==============================================================================
    HELPER PROGRAM: grid_search_for_subsample
    
    Given an `if` condition, run the full 51-point grid on implicate 1 to find
    lambda*, then compute Rubin's Rules beta at lambda* across 5 implicates.
    
    Controls adjusted depending on which dummies are collinear with the subsample.
==============================================================================*/

capture program drop _lambda_for_subsample
program define _lambda_for_subsample, rclass
    syntax , CONDition(string) [DROPEDUC DROPWEALTH]
    
    local base "log_income log_income_sq i.age married_d kids kids_sq race_white retired self_employed has_db_pension has_dc_pension i.year"
    
    * Education dummies: drop if subsample is defined by education
    local educ_ctrl "educ_hs educ_somecol educ_college"
    if "`dropeduc'" != "" local educ_ctrl ""
    
    * Wealth controls: use simpler form (no year interactions) if subsample is wealth-defined
    local wealth_ctrl "i.year#c.log_liq i.year#c.log_liq_sq"
    if "`dropwealth'" != "" local wealth_ctrl "log_liq log_liq_sq"
    
    local controls "`base' `educ_ctrl' `wealth_ctrl'"
    
    * --- Step 1: Grid search on implicate 1 ---
    local best_ll = -1e30
    local best_lam = .
    
    forvalues lam10 = 0/50 {
        local lam = `lam10' / 10
        local lamn = subinstr("`lam'", ".", "_", .)
        
        capture confirm variable experience_`lamn'
        if _rc != 0 continue
        
        capture quietly probit stock_participation experience_`lamn' ///
            `controls' if implicate == 1 & (`condition') [pw=wgt], robust
        if _rc != 0 continue
        
        local ll = e(ll)
        if `ll' > `best_ll' {
            local best_ll = `ll'
            local best_lam = `lam'
        }
    }
    
    if missing(`best_lam') {
        di as error "  GRID SEARCH FAILED for condition: `condition'"
        return local best_lam = .
        return local beta_rr  = .
        return local se_rr    = .
        return local n_obs    = 0
        return local edge     = .
        exit
    }
    
    * --- Step 2: Rubin's Rules at best_lam across 5 implicates ---
    local bestn = subinstr("`best_lam'", ".", "_", .)
    matrix B = J(5, 1, .)
    matrix V = J(5, 1, .)
    local N_avg = 0
    
    forvalues m = 1/5 {
        capture quietly probit stock_participation experience_`bestn' ///
            `controls' if implicate == `m' & (`condition') [pw=wgt], robust
        if _rc == 0 {
            matrix B[`m', 1] = _b[experience_`bestn']
            matrix V[`m', 1] = (_se[experience_`bestn'])^2
            local N_avg = `N_avg' + e(N)
        }
    }
    local N_avg = `N_avg' / 5
    
    mata: st_local("b_rr", strofreal(mean(st_matrix("B"))))
    mata: st_local("W_rr", strofreal(mean(st_matrix("V"))))
    mata: st_local("BB_rr", strofreal(variance(st_matrix("B"))))
    local V_rr = `W_rr' + (1 + 1/5) * `BB_rr'
    local se_rr = sqrt(`V_rr')
    
    * Edge flag: did optimum hit the grid boundary?
    local edge_flag = 0
    if abs(`best_lam' - 0) < 1e-6 | abs(`best_lam' - 5) < 1e-6 local edge_flag = 1
    
    return local best_lam = `best_lam'
    return local beta_rr  = `b_rr'
    return local se_rr    = `se_rr'
    return local n_obs    = `N_avg'
    return local edge     = `edge_flag'
end

/*==============================================================================
    (A) ROLLING 3-WAVE WINDOWS
==============================================================================*/

di as text _newline "====================================================="
di as text "  (A) ROLLING 3-WAVE WINDOWS"
di as text "====================================================="

tempname windows
postfile `windows' window_id start_year mid_year end_year ///
    lambda_star beta_rr se_rr tstat n_obs edge_flag ///
    using "${output}\item5_lambda_by_window.dta", replace

* Windows: {1989,92,95}, {1992,95,98}, ..., {2013,16,19}
local wave_list "1989 1992 1995 1998 2001 2004 2007 2010 2013 2016 2019"
local n_waves : word count `wave_list'
local n_windows = `n_waves' - 2

forvalues w = 1/`n_windows' {
    local y1 : word `w' of `wave_list'
    local y2 : word `=`w'+1' of `wave_list'
    local y3 : word `=`w'+2' of `wave_list'
    
    local condition "year == `y1' | year == `y2' | year == `y3'"
    
    di as text _newline "  Window `w': {`y1', `y2', `y3'}"
    
    _lambda_for_subsample, condition("`condition'")
    
    local lam_w  = r(best_lam)
    local beta_w = r(beta_rr)
    local se_w   = r(se_rr)
    local n_w    = r(n_obs)
    local edge_w = r(edge)
    local t_w = `beta_w' / `se_w'
    
    di as text "    lambda* = " %4.1f `lam_w' ///
        "  beta = " %6.3f `beta_w' ///
        "  se = " %5.3f `se_w' ///
        "  t = " %5.2f `t_w' ///
        "  N/imp = " %6.0f `n_w' ///
        "  edge = `edge_w'"
    
    post `windows' (`w') (`y1') (`y2') (`y3') ///
        (`lam_w') (`beta_w') (`se_w') (`t_w') (`n_w') (`edge_w')
}

postclose `windows'

/*==============================================================================
    (B) BIRTH-COHORT SPLITS
==============================================================================*/

di as text _newline "====================================================="
di as text "  (B) BIRTH-COHORT SPLITS"
di as text "====================================================="

tempname cohorts
postfile `cohorts' cohort_id str25 cohort_label ///
    lambda_star beta_rr se_rr tstat n_obs edge_flag ///
    using "${output}\item5_lambda_by_cohort.dta", replace

local coh_labels `" "Silent (<=1945)" "Boomer (1946-64)" "Gen X (1965-80)" "Millennial (1981-96)" "'

forvalues c = 1/4 {
    local clabel : word `c' of `coh_labels'
    
    di as text _newline "  Cohort `c': `clabel'"
    
    _lambda_for_subsample, condition("cohort == `c'")
    
    local lam_c  = r(best_lam)
    local beta_c = r(beta_rr)
    local se_c   = r(se_rr)
    local n_c    = r(n_obs)
    local edge_c = r(edge)
    local t_c = `beta_c' / `se_c'
    
    di as text "    lambda* = " %4.1f `lam_c' ///
        "  beta = " %6.3f `beta_c' ///
        "  se = " %5.3f `se_c' ///
        "  t = " %5.2f `t_c' ///
        "  N/imp = " %6.0f `n_c' ///
        "  edge = `edge_c'"
    
    post `cohorts' (`c') ("`clabel'") ///
        (`lam_c') (`beta_c') (`se_c') (`t_c') (`n_c') (`edge_c')
}

postclose `cohorts'

/*==============================================================================
    (C) WEALTH QUARTILES
==============================================================================*/

di as text _newline "====================================================="
di as text "  (C) WEALTH QUARTILES"
di as text "====================================================="

tempname wealth_res
postfile `wealth_res' quartile_id str20 quartile_label ///
    lambda_star beta_rr se_rr tstat n_obs edge_flag ///
    using "${output}\item5_lambda_by_wealth.dta", replace

local wq_labels `" "Q1 (bottom)" "Q2" "Q3" "Q4 (top)" "'

forvalues q = 1/4 {
    local qlabel : word `q' of `wq_labels'
    
    di as text _newline "  Wealth Q`q': `qlabel'"
    
    _lambda_for_subsample, condition("wealth_q == `q'") dropwealth
    
    local lam_q  = r(best_lam)
    local beta_q = r(beta_rr)
    local se_q   = r(se_rr)
    local n_q    = r(n_obs)
    local edge_q = r(edge)
    local t_q = `beta_q' / `se_q'
    
    di as text "    lambda* = " %4.1f `lam_q' ///
        "  beta = " %6.3f `beta_q' ///
        "  se = " %5.3f `se_q' ///
        "  t = " %5.2f `t_q' ///
        "  N/imp = " %6.0f `n_q' ///
        "  edge = `edge_q'"
    
    post `wealth_res' (`q') ("`qlabel'") ///
        (`lam_q') (`beta_q') (`se_q') (`t_q') (`n_q') (`edge_q')
}

postclose `wealth_res'

/*==============================================================================
    (D) EDUCATION LEVELS
==============================================================================*/

di as text _newline "====================================================="
di as text "  (D) EDUCATION LEVELS"
di as text "====================================================="

tempname educ_res
postfile `educ_res' educ_id str20 educ_label ///
    lambda_star beta_rr se_rr tstat n_obs edge_flag ///
    using "${output}\item5_lambda_by_education.dta", replace

local ed_labels `" "<High School" "High School" "Some College" "College+" "'

forvalues e = 1/4 {
    local elabel : word `e' of `ed_labels'
    
    di as text _newline "  Education `e': `elabel'"
    
    _lambda_for_subsample, condition("educ_level == `e'") dropeduc
    
    local lam_e  = r(best_lam)
    local beta_e = r(beta_rr)
    local se_e   = r(se_rr)
    local n_e    = r(n_obs)
    local edge_e = r(edge)
    local t_e = `beta_e' / `se_e'
    
    di as text "    lambda* = " %4.1f `lam_e' ///
        "  beta = " %6.3f `beta_e' ///
        "  se = " %5.3f `se_e' ///
        "  t = " %5.2f `t_e' ///
        "  N/imp = " %6.0f `n_e' ///
        "  edge = `edge_e'"
    
    post `educ_res' (`e') ("`elabel'") ///
        (`lam_e') (`beta_e') (`se_e') (`t_e') (`n_e') (`edge_e')
}

postclose `educ_res'

/*==============================================================================
    CONSOLIDATE AND EXPORT
==============================================================================*/

* Combine all four sources into a single CSV for the thesis
use "${output}\item5_lambda_by_window.dta", clear
gen split_type = "window"
gen group_id = window_id
gen group_label = "{" + string(start_year) + "," + string(mid_year) + "," + string(end_year) + "}"
keep split_type group_id group_label lambda_star beta_rr se_rr tstat n_obs edge_flag
tempfile all_windows
save `all_windows'

use "${output}\item5_lambda_by_cohort.dta", clear
gen split_type = "cohort"
rename cohort_id group_id
rename cohort_label group_label
keep split_type group_id group_label lambda_star beta_rr se_rr tstat n_obs edge_flag
tempfile all_cohorts
save `all_cohorts'

use "${output}\item5_lambda_by_wealth.dta", clear
gen split_type = "wealth"
rename quartile_id group_id
rename quartile_label group_label
keep split_type group_id group_label lambda_star beta_rr se_rr tstat n_obs edge_flag
tempfile all_wealth
save `all_wealth'

use "${output}\item5_lambda_by_education.dta", clear
gen split_type = "education"
rename educ_id group_id
rename educ_label group_label
keep split_type group_id group_label lambda_star beta_rr se_rr tstat n_obs edge_flag

append using `all_wealth' `all_cohorts' `all_windows'
order split_type group_id group_label
sort split_type group_id

export delimited using "${output}\item5_lambda_heterogeneity.csv", replace

di as text _newline "====================================================="
di as text "    ITEM 5: LAMBDA HETEROGENEITY SUMMARY"
di as text "====================================================="
list split_type group_label lambda_star beta_rr se_rr tstat n_obs edge_flag, ///
    sepby(split_type) noobs clean

/*==============================================================================
    FIGURES
==============================================================================*/

* --- Figure: rolling-window lambda trajectory ---
use "${output}\item5_lambda_by_window.dta", clear

twoway (connected lambda_star mid_year, ///
        lcolor(navy) mcolor(navy) msymbol(circle) msize(small) lwidth(medthin)), ///
    title("") ///
    ytitle("Optimal {&lambda}*", size(medsmall)) ///
    xtitle("Middle year of rolling 3-wave window", size(medsmall)) ///
    xlabel(1992(3)2016, labsize(small)) ///
    ylabel(0(0.5)5, labsize(small) angle(horizontal) ///
        grid glcolor(gs14) glpattern(solid)) ///
    yline(1.2, lcolor(cranberry) lpattern(dash) lwidth(thin)) ///
    text(1.3 1993 "Pooled point estimate ({&lambda} = 1.2)", ///
        size(vsmall) color(cranberry) place(ne)) ///
    graphregion(color(white) margin(small)) ///
    plotregion(color(white) margin(medsmall))
graph export "${output}\item5_lambda_by_window.png", replace width(1800)

/*    note("Notes: Each point is the optimal {&lambda} from a grid search on a 3-wave rolling window." ///
         "x-axis = middle survey year of the window. Implicate 1 for the grid search," ///
         "Rubin's Rules for the reported {&beta} at {&lambda}*.", ///
         size(vsmall) color(gs6)) /// */

* --- Figure: lambda by cohort ---
use "${output}\item5_lambda_by_cohort.dta", clear

twoway (bar lambda_star cohort_id, ///
        fcolor(navy) lcolor(navy) barw(0.6)), ///
    title("") ///
    ytitle("Optimal {&lambda}*", size(medsmall)) ///
    xtitle("Birth cohort", size(medsmall)) ///
    xlabel(1 "Silent" 2 "Boomer" 3 "Gen X" 4 "Millennial", labsize(small)) ///
    ylabel(0(0.5)5, labsize(small) angle(horizontal) ///
        grid glcolor(gs14) glpattern(solid)) ///
    yline(1.2, lcolor(cranberry) lpattern(dash) lwidth(thin)) ///
    text(1.3 0.6 "Pooled ({&lambda}=1.2)", ///
        size(vsmall) color(cranberry) place(ne)) ///
    graphregion(color(white) margin(small)) ///
    plotregion(color(white) margin(medsmall))
graph export "${output}\item5_lambda_by_cohort.png", replace width(1800)

/*    note("Notes: Optimal {&lambda} from grid search within each birth cohort." ///
         "Implicate 1 for the grid search.", ///
         size(vsmall) color(gs6)) /// */

* --- Figure: lambda by wealth quartile ---
use "${output}\item5_lambda_by_wealth.dta", clear

twoway (bar lambda_star quartile_id, ///
        fcolor(navy) lcolor(navy) barw(0.6)), ///
    title("") ///
    ytitle("Optimal {&lambda}*", size(medsmall)) ///
    xtitle("Liquid-assets quartile (within-year)", size(medsmall)) ///
    xlabel(1 "Q1" 2 "Q2" 3 "Q3" 4 "Q4", labsize(small)) ///
    ylabel(0(0.5)5, labsize(small) angle(horizontal) ///
        grid glcolor(gs14) glpattern(solid)) ///
    yline(1.2, lcolor(cranberry) lpattern(dash) lwidth(thin)) ///
    graphregion(color(white) margin(small)) ///
    plotregion(color(white) margin(medsmall))
graph export "${output}\item5_lambda_by_wealth.png", replace width(1800)

/*    note("Notes: Optimal {&lambda} from grid search within each liquid-assets quartile." ///
         "Quartiles assigned using the implicate-1 within-year distribution.", ///
         size(vsmall) color(gs6)) /// */

* --- Figure: lambda by education ---
use "${output}\item5_lambda_by_education.dta", clear

twoway (bar lambda_star educ_id, ///
        fcolor(navy) lcolor(navy) barw(0.6)), ///
    title("") ///
    ytitle("Optimal {&lambda}*", size(medsmall)) ///
    xtitle("Education level", size(medsmall)) ///
    xlabel(1 "<HS" 2 "HS" 3 "Some Coll" 4 "College+", labsize(small)) ///
    ylabel(0(0.5)5, labsize(small) angle(horizontal) ///
        grid glcolor(gs14) glpattern(solid)) ///
    yline(1.2, lcolor(cranberry) lpattern(dash) lwidth(thin)) ///
    graphregion(color(white) margin(small)) ///
    plotregion(color(white) margin(medsmall))
graph export "${output}\item5_lambda_by_education.png", replace width(1800)

/*    note("Notes: Optimal {&lambda} from grid search within each education level." ///
         "Education dummies dropped from the control set to avoid collinearity.", ///
         size(vsmall) color(gs6)) /// */

timer off 99
quietly timer list 99
di as text _newline "====================================================="
di as text "    ITEM 5 COMPLETE  (total runtime: " %6.1f r(t99) " seconds)"
di as text "====================================================="

log close
