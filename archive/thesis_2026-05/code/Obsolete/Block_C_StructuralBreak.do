/*==============================================================================
    BLOCK C: Structural Break Analysis
    
    Part 1: Grid search pre-2008 and post-2008 (implicate 1)
    Part 2: Formal Likelihood Ratio test for structural break
    Part 3: Placebo break tests (1998, 2001, 2013)
    Part 4: Main pre/post regression tables (all 5 implicates, Rubin's Rules)
    
    Requires: scf_final_grid.dta (from 3.2)
==============================================================================*/

clear all
set more off

global cleaned "C:\Users\chb26\OneDrive\Desktop\EME\Dataset\Cleaned"
global output  "C:\Users\chb26\OneDrive\Desktop\EME\Output"

capture mkdir "$output"

capture log close
log using "${output}\block_c.log", replace text

timer clear
timer on 1

/*##############################################################################
    PART 1: PRE/POST 2008 GRID SEARCH (Implicate 1)
    
    Find period-specific optimal lambdas for stock participation.
    We focus on participation since it's the strongest model.
##############################################################################*/

use "${cleaned}\scf_final_grid.dta", clear

capture drop implicate
gen implicate = mod(y1, 10)
keep if implicate == 1
drop implicate

* Derived variables
capture drop age_sq
capture drop log_income_sq
capture drop log_liq_sq
capture drop married_d
gen age_sq       = age^2
gen log_income_sq = log_income^2
gen log_liq_sq   = log_liq^2
gen married_d    = (married == 1)

di as text "Observations (implicate 1): " _N
count if year <= 2007
local n_pre = r(N)
count if year >= 2010
local n_post = r(N)
di as text "  Pre-2008 (1989-2007):  `n_pre'"
di as text "  Post-2008 (2010-2019): `n_post'"

* Controls (same as Block B, no pct_liq_in_dc for participation)
global controls_part "log_income log_income_sq log_liq log_liq_sq age age_sq educ_hs educ_somecol educ_college married_d kids kids_sq race_white retired self_employed has_db_pension has_dc_pension i.year"

/*==============================================================================
    Grid Search: PRE-2008
==============================================================================*/

di as text _newline "=========================================================="
di as text "    GRID SEARCH: PRE-2008 (1989-2007)"
di as text "=========================================================="

tempname res_pre
postfile `res_pre' lambda ll_part beta_part se_part ///
    using "${output}\grid_pre2008.dta", replace

forvalues lam_int = 0/50 {
    local lam = `lam_int' / 10
    local lam_name = subinstr("`lam'", ".", "_", .)
    
    if mod(`lam_int', 10) == 0 {
        di as text "  Pre-2008: lambda = `lam' ..."
    }
    
    quietly probit stock_participation experience_`lam_name' $controls_part ///
        if year <= 2007, robust
    
    local ll   = e(ll)
    local beta = _b[experience_`lam_name']
    local se   = _se[experience_`lam_name']
    
    post `res_pre' (`lam') (`ll') (`beta') (`se')
}

postclose `res_pre'

/*==============================================================================
    Grid Search: POST-2008
==============================================================================*/

di as text _newline "=========================================================="
di as text "    GRID SEARCH: POST-2008 (2010-2019)"
di as text "=========================================================="

tempname res_post
postfile `res_post' lambda ll_part beta_part se_part ///
    using "${output}\grid_post2008.dta", replace

forvalues lam_int = 0/50 {
    local lam = `lam_int' / 10
    local lam_name = subinstr("`lam'", ".", "_", .)
    
    if mod(`lam_int', 10) == 0 {
        di as text "  Post-2008: lambda = `lam' ..."
    }
    
    quietly probit stock_participation experience_`lam_name' $controls_part ///
        if year >= 2010, robust
    
    local ll   = e(ll)
    local beta = _b[experience_`lam_name']
    local se   = _se[experience_`lam_name']
    
    post `res_post' (`lam') (`ll') (`beta') (`se')
}

postclose `res_post'

/*==============================================================================
    Find Period-Specific Optimal Lambdas
==============================================================================*/

* Pre-2008
use "${output}\grid_pre2008.dta", clear
gsort -ll_part
local lam_pre      = lambda[1]
local ll_pre_opt   = ll_part[1]
local beta_pre_opt = beta_part[1]
local se_pre_opt   = se_part[1]

* Post-2008
use "${output}\grid_post2008.dta", clear
gsort -ll_part
local lam_post      = lambda[1]
local ll_post_opt   = ll_part[1]
local beta_post_opt = beta_part[1]
local se_post_opt   = se_part[1]

di as text _newline "=========================================================="
di as text "    OPTIMAL LAMBDA BY PERIOD (Participation)"
di as text "=========================================================="
di as text ""
di as text "  Pre-2008:  lambda = " %3.1f `lam_pre'  "   beta = " %6.3f `beta_pre_opt'  " (" %5.3f `se_pre_opt' ")"
di as text "  Post-2008: lambda = " %3.1f `lam_post' "   beta = " %6.3f `beta_post_opt' " (" %5.3f `se_post_opt' ")"
di as text "  Change:    " %3.1f = `lam_post' - `lam_pre'
di as text ""
di as text "  If lambda decreased: memory LENGTHENED (distant past retains weight)"
di as text "  If lambda increased: memory SHORTENED (stronger recency bias)"
di as text "=========================================================="

/*==============================================================================
    Comparison Plot
==============================================================================*/

use "${output}\grid_pre2008.dta", clear
rename ll_part ll_pre
rename beta_part beta_pre
rename se_part se_pre

merge 1:1 lambda using "${output}\grid_post2008.dta", nogen
rename ll_part ll_post
rename beta_part beta_post
rename se_part se_post

sort lambda

* Normalize log-likelihoods for visual comparison (different sample sizes)
egen ll_pre_std = std(ll_pre)
egen ll_post_std = std(ll_post)

twoway (connected ll_pre_std lambda, lcolor(blue) mcolor(blue) msymbol(circle) msize(small)) ///
       (connected ll_post_std lambda, lcolor(red) mcolor(red) msymbol(square) msize(small)), ///
    title("Participation: Log-Likelihood by Lambda") ///
    subtitle("Pre-2008 vs Post-2008 (standardized)") ///
    ytitle("Standardized Log-Likelihood") xtitle("Lambda ({&lambda})") ///
    xline(`lam_pre', lcolor(blue) lpattern(dash)) ///
    xline(`lam_post', lcolor(red) lpattern(dash)) ///
    xlabel(0(0.5)5) ///
    legend(order(1 "Pre-2008 ({&lambda}*=`lam_pre')" ///
                 2 "Post-2008 ({&lambda}*=`lam_post')") rows(1))
graph export "${output}\grid_compare_pre_post.png", replace width(1200)

* Beta comparison
twoway (connected beta_pre lambda, lcolor(blue) mcolor(blue) msymbol(circle) msize(small)) ///
       (connected beta_post lambda, lcolor(red) mcolor(red) msymbol(square) msize(small)), ///
    title("Experience Coefficient ({&beta}) by Lambda: Participation") ///
    subtitle("Pre-2008 vs Post-2008") ///
    ytitle("Coefficient") xtitle("Lambda ({&lambda})") ///
    xlabel(0(0.5)5) yline(0, lcolor(gray) lpattern(dot)) ///
    legend(order(1 "Pre-2008" 2 "Post-2008") rows(1))
graph export "${output}\grid_compare_betas.png", replace width(1200)

save "${output}\grid_comparison.dta", replace

/*##############################################################################
    PART 2: FORMAL LIKELIHOOD RATIO TEST
    
    H0: lambda_pre = lambda_post and beta_pre = beta_post (parameter stability)
    HA: parameters differ across regimes
    
    LR = -2 * [LL_pooled - (LL_pre + LL_post)]
    
    Under H0, LR ~ chi2(2) since we free 2 parameters (lambda and beta)
    
    We use the POOLED optimal lambda from Block B (0.6) for the restricted model,
    and period-specific optimal lambdas for the unrestricted models.
##############################################################################*/

di as text _newline "=========================================================="
di as text "    PART 2: LIKELIHOOD RATIO TEST FOR STRUCTURAL BREAK"
di as text "=========================================================="

* Reload data (implicate 1)
use "${cleaned}\scf_final_grid.dta", clear
gen implicate = mod(y1, 10)
keep if implicate == 1
drop implicate

capture drop age_sq log_income_sq log_liq_sq married_d
gen age_sq       = age^2
gen log_income_sq = log_income^2
gen log_liq_sq   = log_liq^2
gen married_d    = (married == 1)

* --- Pooled model (restricted: same lambda for all years) ---
* Using lambda = 0.6 from Block B pooled grid search
quietly probit stock_participation experience__6 $controls_part, robust
local ll_pooled = e(ll)
local N_pooled  = e(N)
di as text "  Pooled LL (lambda=0.6):     " %12.2f `ll_pooled' "  N=" `N_pooled'

* --- Pre-2008 model (unrestricted) ---
* Convert pre-2008 optimal lambda to variable name
local lam_pre_clean : di %3.1f `lam_pre'
local var_pre = subinstr("`lam_pre_clean'", ".", "_", .)
* Handle lambda < 1 (Stata stores .X not 0.X)
if `lam_pre' < 1 & `lam_pre' > 0 {
    local var_pre = "_`var_pre'"
}
* Handle lambda = 0
if `lam_pre' == 0 {
    local var_pre = "0"
}

di as text "  Pre-2008 experience var: experience_`var_pre'"
quietly probit stock_participation experience_`var_pre' $controls_part ///
    if year <= 2007, robust
local ll_pre = e(ll)
local N_pre  = e(N)
di as text "  Pre-2008 LL (lambda=`lam_pre'):  " %12.2f `ll_pre' "  N=" `N_pre'

* --- Post-2008 model (unrestricted) ---
local lam_post_clean : di %3.1f `lam_post'
local var_post = subinstr("`lam_post_clean'", ".", "_", .)
if `lam_post' < 1 & `lam_post' > 0 {
    local var_post = "_`var_post'"
}
if `lam_post' == 0 {
    local var_post = "0"
}

di as text "  Post-2008 experience var: experience_`var_post'"
quietly probit stock_participation experience_`var_post' $controls_part ///
    if year >= 2010, robust
local ll_post = e(ll)
local N_post  = e(N)
di as text "  Post-2008 LL (lambda=`lam_post'): " %12.2f `ll_post' "  N=" `N_post'

* --- Compute LR statistic ---
local LR = -2 * (`ll_pooled' - (`ll_pre' + `ll_post'))
local df = 2
local p_value = chi2tail(`df', `LR')

di as text _newline "=========================================================="
di as text "    LIKELIHOOD RATIO TEST RESULTS"
di as text "=========================================================="
di as text ""
di as text "  LL_pooled  = " %12.2f `ll_pooled'
di as text "  LL_pre     = " %12.2f `ll_pre'
di as text "  LL_post    = " %12.2f `ll_post'
di as text ""
di as text "  LR statistic = " %8.2f `LR'
di as text "  Degrees of freedom = `df'"
di as text "  p-value = " %8.6f `p_value'
di as text ""
if `p_value' < 0.01 {
    di as text "  RESULT: Reject H0 at 1% level. Structural break confirmed."
}
else if `p_value' < 0.05 {
    di as text "  RESULT: Reject H0 at 5% level. Structural break confirmed."
}
else if `p_value' < 0.10 {
    di as text "  RESULT: Reject H0 at 10% level. Weak evidence of break."
}
else {
    di as text "  RESULT: Cannot reject H0. No significant structural break."
}
di as text "=========================================================="

/*##############################################################################
    PART 3: PLACEBO BREAK TESTS
    
    Run the same LR test using alternative (fake) break dates:
    1998, 2001, 2013
    
    If LR is large ONLY at 2008, the break is specific to the crisis.
    If LR is large at all dates, it's a secular drift.
##############################################################################*/

di as text _newline "=========================================================="
di as text "    PART 3: PLACEBO STRUCTURAL BREAK TESTS"
di as text "=========================================================="

* Store the real 2008 result for comparison
local LR_2008 = `LR'
local p_2008  = `p_value'

* Placebo dates to test
local placebo_dates "1998 2001 2013"

foreach cutoff of local placebo_dates {
    
    di as text _newline "--- Placebo break at `cutoff' ---"
    
    * Grid search for pre-cutoff optimal lambda
    local best_ll_pre = -1e20
    local best_lam_pre = 0
    
    forvalues lam_int = 0/50 {
        local lam = `lam_int' / 10
        local lam_name = subinstr("`lam'", ".", "_", .)
        
        quietly probit stock_participation experience_`lam_name' $controls_part ///
            if year <= `cutoff', robust
        
        if e(ll) > `best_ll_pre' {
            local best_ll_pre = e(ll)
            local best_lam_pre = `lam'
        }
    }
    
    * Grid search for post-cutoff optimal lambda
    local next_year = `cutoff' + 3  // SCF is triennial
    local best_ll_post = -1e20
    local best_lam_post = 0
    
    forvalues lam_int = 0/50 {
        local lam = `lam_int' / 10
        local lam_name = subinstr("`lam'", ".", "_", .)
        
        quietly probit stock_participation experience_`lam_name' $controls_part ///
            if year >= `next_year', robust
        
        if e(ll) > `best_ll_post' {
            local best_ll_post = e(ll)
            local best_lam_post = `lam'
        }
    }
    
    * Compute placebo LR
    local LR_placebo = -2 * (`ll_pooled' - (`best_ll_pre' + `best_ll_post'))
    local p_placebo = chi2tail(2, `LR_placebo')
    
    di as text "  Pre-`cutoff' optimal lambda:  " %3.1f `best_lam_pre' "  LL = " %12.2f `best_ll_pre'
    di as text "  Post-`cutoff' optimal lambda: " %3.1f `best_lam_post' "  LL = " %12.2f `best_ll_post'
    di as text "  LR statistic = " %8.2f `LR_placebo'
    di as text "  p-value = " %8.6f `p_placebo'
    
    local LR_`cutoff' = `LR_placebo'
    local p_`cutoff'  = `p_placebo'
}

* Summary table of all break tests
di as text _newline "=========================================================="
di as text "    PLACEBO TEST SUMMARY"
di as text "=========================================================="
di as text ""
di as text "  Break Date   |   LR Statistic   |   p-value   |  Significant?"
di as text "  -----------------------------------------------------------"
di as text "  2008 (real)  |   " %8.2f `LR_2008' "       |  " %8.6f `p_2008' "  |  " cond(`p_2008'<0.05, "YES ***", cond(`p_2008'<0.10, "YES *", "NO"))
foreach cutoff of local placebo_dates {
    di as text "  `cutoff' (placebo)|   " %8.2f `LR_`cutoff'' "       |  " %8.6f `p_`cutoff'' "  |  " cond(`p_`cutoff''<0.05, "YES ***", cond(`p_`cutoff''<0.10, "YES *", "NO"))
}
di as text "  -----------------------------------------------------------"
di as text ""
di as text "  If 2008 is the only significant break -> Crisis-specific"
di as text "  If all dates significant -> Secular drift / Information Age"
di as text "=========================================================="

/*##############################################################################
    PART 4: PRE/POST REGRESSIONS WITH RUBIN'S RULES
    
    Run the participation probit on each sub-period using all 5 implicates
    at the period-specific optimal lambda.
##############################################################################*/

di as text _newline "=========================================================="
di as text "    PART 4: PRE/POST REGRESSIONS (Rubin's Rules)"
di as text "=========================================================="

* Reload full data
use "${cleaned}\scf_final_grid.dta", clear
gen implicate = mod(y1, 10)

capture drop age_sq log_income_sq log_liq_sq married_d
gen age_sq       = age^2
gen log_income_sq = log_income^2
gen log_liq_sq   = log_liq^2
gen married_d    = (married == 1)

* Build variable names for period-specific lambdas
* Pre-2008 lambda
local lam_pre_clean : di %3.1f `lam_pre'
local var_pre = subinstr("`lam_pre_clean'", ".", "_", .)
if `lam_pre' < 1 & `lam_pre' > 0 {
    local var_pre = "_`var_pre'"
}
if `lam_pre' == 0 {
    local var_pre = "0"
}

* Post-2008 lambda
local lam_post_clean : di %3.1f `lam_post'
local var_post = subinstr("`lam_post_clean'", ".", "_", .)
if `lam_post' < 1 & `lam_post' > 0 {
    local var_post = "_`var_post'"
}
if `lam_post' == 0 {
    local var_post = "0"
}

di as text "  Pre-2008:  lambda=`lam_pre'  var=experience_`var_pre'"
di as text "  Post-2008: lambda=`lam_post' var=experience_`var_post'"

/*==============================================================================
    Pre-2008 Participation (Probit) - Rubin's Rules
==============================================================================*/

di as text _newline "--- Pre-2008 Participation ---"

matrix b_pre = J(5, 1, .)
matrix v_pre = J(5, 1, .)

forvalues m = 1/5 {
    quietly probit stock_participation experience_`var_pre' ///
        $controls_part if implicate == `m' & year <= 2007 [pw=wgt], robust
    
    matrix b_pre[`m', 1] = _b[experience_`var_pre']
    matrix v_pre[`m', 1] = (_se[experience_`var_pre'])^2
    
    if `m' == 1 {
        est store part_pre_imp1
        local N_pre_mi = e(N)
    }
    
    di as text "  Implicate `m': beta = " %7.3f _b[experience_`var_pre'] ///
        "  se = " %6.3f _se[experience_`var_pre']
}

mata {
    b = st_matrix("b_pre")
    v = st_matrix("v_pre")
    b_bar = mean(b)
    W = mean(v)
    B = variance(b)
    V_total = W + (1 + 1/5) * B
    se_total = sqrt(V_total)
    st_local("b_pre_final", strofreal(b_bar))
    st_local("se_pre_final", strofreal(se_total))
    st_local("t_pre_final", strofreal(b_bar / se_total))
}

di as text _newline "  RUBIN'S RULES (Pre-2008): beta = `b_pre_final'  se = `se_pre_final'  t = `t_pre_final'"

/*==============================================================================
    Post-2008 Participation (Probit) - Rubin's Rules
==============================================================================*/

di as text _newline "--- Post-2008 Participation ---"

matrix b_post = J(5, 1, .)
matrix v_post = J(5, 1, .)

forvalues m = 1/5 {
    quietly probit stock_participation experience_`var_post' ///
        $controls_part if implicate == `m' & year >= 2010 [pw=wgt], robust
    
    matrix b_post[`m', 1] = _b[experience_`var_post']
    matrix v_post[`m', 1] = (_se[experience_`var_post'])^2
    
    if `m' == 1 {
        est store part_post_imp1
        local N_post_mi = e(N)
    }
    
    di as text "  Implicate `m': beta = " %7.3f _b[experience_`var_post'] ///
        "  se = " %6.3f _se[experience_`var_post']
}

mata {
    b = st_matrix("b_post")
    v = st_matrix("v_post")
    b_bar = mean(b)
    W = mean(v)
    B = variance(b)
    V_total = W + (1 + 1/5) * B
    se_total = sqrt(V_total)
    st_local("b_post_final", strofreal(b_bar))
    st_local("se_post_final", strofreal(se_total))
    st_local("t_post_final", strofreal(b_bar / se_total))
}

di as text _newline "  RUBIN'S RULES (Post-2008): beta = `b_post_final'  se = `se_post_final'  t = `t_post_final'"

/*==============================================================================
    STRUCTURAL BREAK SUMMARY TABLE
==============================================================================*/

di as text _newline "=========================================================="
di as text "    TABLE 3: STRUCTURAL BREAK IN EXPERIENCE EFFECT"
di as text "    (Stock Market Participation, Probit)"
di as text "=========================================================="
di as text ""
di as text "                        Pre-2008        Post-2008       Change"
di as text "                       (1989-2007)     (2010-2019)"
di as text "-------------------------------------------------------------------"
di as text "Optimal Lambda          " %4.1f `lam_pre' "            " %4.1f `lam_post' "            " %4.1f = `lam_post' - `lam_pre'
di as text ""
di as text "Experienced Return     " %7.3f = real("`b_pre_final'") "         " %7.3f = real("`b_post_final'")
di as text "  (Rubin's Rules SE)   (" %5.3f = real("`se_pre_final'") ")        (" %5.3f = real("`se_post_final'") ")"
di as text ""
di as text "N (per implicate)      " %6.0f `N_pre_mi' "          " %6.0f `N_post_mi'
di as text "-------------------------------------------------------------------"
di as text ""
di as text "LR Test for Break:     LR = " %8.2f `LR' "   p = " %8.6f `p_value'
di as text "-------------------------------------------------------------------"
di as text "Controls: Same as Table 2 (excluding pct_liq_in_dc)"
di as text "Year FE: Yes (within each sub-period)"
di as text "=========================================================="

/*==============================================================================
    EXPORT
==============================================================================*/

esttab part_pre_imp1 part_post_imp1 using "${output}\table3_structural_break.rtf", ///
    cells(b(star fmt(3)) se(par fmt(3))) ///
    star(* 0.10 ** 0.05 *** 0.01) ///
    stats(N r2_p, fmt(0 3) labels("Observations" "Pseudo R²")) ///
    drop(*.year*) ///
    label replace ///
    title("Table 3: Structural Break in Experience Effect (Participation)") ///
    mtitles("Pre-2008 ({&lambda}=`lam_pre')" "Post-2008 ({&lambda}=`lam_post')") ///
    addnotes("Robust SE. Year FE included." ///
             "Rubin's Rules estimates reported in text." ///
             "LR test: `LR' (p=`p_value')" ///
             "*** p<0.01, ** p<0.05, * p<0.10")

/*==============================================================================
    SUMMARY
==============================================================================*/

timer off 1
timer list 1

di as text _newline "=========================================================="
di as text "    BLOCK C COMPLETE"
di as text "=========================================================="
di as text ""
di as text "Grid search:    ${output}\grid_pre2008.dta"
di as text "                ${output}\grid_post2008.dta"
di as text "Comparison:     ${output}\grid_comparison.dta"
di as text "Plots:          ${output}\grid_compare_*.png"
di as text "Table 3:        ${output}\table3_structural_break.rtf"
di as text ""
di as text "KEY FINDINGS:"
di as text "  Pre-2008 lambda:  `lam_pre'"
di as text "  Post-2008 lambda: `lam_post'"
di as text "  LR test:          " %8.2f `LR' " (p=" %6.4f `p_value' ")"
di as text ""
di as text "NEXT: Run Block D (Asymmetric Learning)"
di as text "=========================================================="

log close