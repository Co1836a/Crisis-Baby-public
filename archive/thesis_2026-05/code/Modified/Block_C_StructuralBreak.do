/*==============================================================================
    BLOCK C: Structural Break Analysis
    
    Part 1: Grid search pre-2008 and post-2008 (implicate 1)
    Part 2: Formal Likelihood Ratio test for structural break
    Part 3: Placebo break tests (1998, 2001, 2013)
    Part 4: Main pre/post regression tables (all 5 implicates, Rubin's Rules)
    
    Requires: scf_final_grid.dta (from 3.2)
    
    GRAPH CHANGES ONLY: QJE-style formatting applied to comparison plots.
    All estimation code is identical to the original.
==============================================================================*/

clear all
set more off

global cleaned "C:\Users\chb26\OneDrive\Desktop\EME\Dataset\Cleaned"
global output  "C:\Users\chb26\OneDrive\Desktop\EME\Output\Modified"

capture log close
log using "${output}\block_c.log", replace text

capture mkdir "$output"

timer clear
timer on 1

/*==============================================================================
    GRAPH SCHEME: QJE-style
==============================================================================*/

set scheme s2mono
graph set window fontface "Times New Roman"

/*##############################################################################
    PART 1: PRE/POST 2008 GRID SEARCH (Implicate 1)
##############################################################################*/

use "${cleaned}\scf_final_grid.dta", clear

capture drop implicate
gen implicate = mod(y1, 10)
keep if implicate == 1
drop implicate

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

global controls_part "log_income log_income_sq i.year#c.log_liq i.year#c.log_liq_sq i.age educ_hs educ_somecol educ_college married_d kids kids_sq race_white retired self_employed has_db_pension has_dc_pension i.year"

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
        if year <= 2007 [pw=wgt], robust
    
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
        if year >= 2010 [pw=wgt], robust
    
    local ll   = e(ll)
    local beta = _b[experience_`lam_name']
    local se   = _se[experience_`lam_name']
    
    post `res_post' (`lam') (`ll') (`beta') (`se')
}

postclose `res_post'

/*==============================================================================
    Find Period-Specific Optimal Lambdas
==============================================================================*/

use "${output}\grid_pre2008.dta", clear
gsort -ll_part
local lam_pre   : di %3.1f lambda[1]
local ll_pre_opt   = ll_part[1]
local beta_pre_opt = beta_part[1]
local se_pre_opt   = se_part[1]

use "${output}\grid_post2008.dta", clear
gsort -ll_part
local lam_post  : di %3.1f lambda[1]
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
    Comparison Plots — QJE Style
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

egen ll_pre_std = std(ll_pre)
egen ll_post_std = std(ll_post)

* --- Figure 5: Log-likelihood comparison (standardised) ---
twoway (connected ll_pre_std lambda, ///
        lcolor(navy) mcolor(navy) msymbol(circle) msize(small) lwidth(medthin)) ///
       (connected ll_post_std lambda, ///
        lcolor(cranberry) mcolor(cranberry) msymbol(square) msize(small) lwidth(medthin)), ///
    title("") ///
    ytitle("Standardised log-likelihood", size(medsmall)) ///
    xtitle("Weighting parameter ({&lambda})", size(medsmall)) ///
    xline(`lam_pre', lcolor(navy) lpattern(dash) lwidth(thin)) ///
    xline(`lam_post', lcolor(cranberry) lpattern(dash) lwidth(thin)) ///
    xlabel(0(0.5)5, labsize(small)) ///
    ylabel(, labsize(small) angle(horizontal) ///
        grid glcolor(gs14) glpattern(solid)) ///
    legend(order(1 "Pre-2008 ({&lambda}* = `lam_pre')" ///
                 2 "Post-2008 ({&lambda}* = `lam_post')") ///
        rows(1) size(small) region(lcolor(white)) ///
        ring(0) position(1)) ///
    graphregion(color(white) margin(small)) ///
    plotregion(color(white) margin(medsmall))
graph export "${output}\grid_compare_pre_post.png", replace width(1800)

/*    note("Notes: Stock market participation (probit). Log-likelihoods standardised within each subsample." ///
         "Dashed vertical lines indicate period-specific optimal {&lambda}. Implicate 1.", ///
         size(vsmall) color(gs6)) /// */

* --- Figure 6: Beta comparison ---
twoway (connected beta_pre lambda, ///
        lcolor(navy) mcolor(navy) msymbol(circle) msize(small) lwidth(medthin)) ///
       (connected beta_post lambda, ///
        lcolor(cranberry) mcolor(cranberry) msymbol(square) msize(small) lwidth(medthin)), ///
    title("") ///
    ytitle("Coefficient on experienced return ({&beta})", size(medsmall)) ///
    xtitle("Weighting parameter ({&lambda})", size(medsmall)) ///
    xlabel(0(0.5)5, labsize(small)) ///
    ylabel(, labsize(small) angle(horizontal) ///
        grid glcolor(gs14) glpattern(solid)) ///
    yline(0, lcolor(gs10) lpattern(dot) lwidth(thin)) ///
    legend(order(1 "Pre-2008" 2 "Post-2008") ///
        rows(1) size(small) region(lcolor(white)) ///
        ring(0) position(1)) ///
    graphregion(color(white) margin(small)) ///
    plotregion(color(white) margin(medsmall))
graph export "${output}\grid_compare_betas.png", replace width(1800)

/*     note("Notes: Experience coefficient from participation probit at each {&lambda}. Implicate 1, robust SE." ///
         "Pre-2008: 1989{&ndash}2007 (N = `n_pre'). Post-2008: 2010{&ndash}2019 (N = `n_post').", ///
         size(vsmall) color(gs6)) /// */

save "${output}\grid_comparison.dta", replace


/*

/*##############################################################################
    PART 2: FORMAL LIKELIHOOD RATIO TEST
##############################################################################*/

di as text _newline "=========================================================="
di as text "    PART 2: LIKELIHOOD RATIO TEST FOR STRUCTURAL BREAK"
di as text "=========================================================="

use "${cleaned}\scf_final_grid.dta", clear
gen implicate = mod(y1, 10)
keep if implicate == 1
drop implicate

capture drop age_sq
capture drop log_income_sq
capture drop log_liq_sq
capture drop married_d
gen age_sq       = age^2
gen log_income_sq = log_income^2
gen log_liq_sq   = log_liq^2
gen married_d    = (married == 1)

quietly probit stock_participation experience__6 $controls_part, robust
local ll_pooled = e(ll)
local N_pooled  = e(N)
di as text "  Pooled LL (lambda=0.6):     " %12.2f `ll_pooled' "  N=" `N_pooled'

local lam_pre_clean : di %3.1f `lam_pre'
local var_pre = subinstr("`lam_pre_clean'", ".", "_", .)
if `lam_pre' < 1 & `lam_pre' > 0 {
    local var_pre = "_`var_pre'"
}
if `lam_pre' == 0 {
    local var_pre = "0"
}

di as text "  Pre-2008 experience var: experience_`var_pre'"
quietly probit stock_participation experience_`var_pre' $controls_part ///
    if year <= 2007, robust
local ll_pre = e(ll)
local N_pre  = e(N)
di as text "  Pre-2008 LL (lambda=`lam_pre'):  " %12.2f `ll_pre' "  N=" `N_pre'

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


*/

/*##############################################################################
    PART 2: CHOW-STYLE INTERACTION TEST FOR STRUCTURAL BREAK
    
    Tests whether the experience coefficient differs across the 2008 break
    using a single pooled probit with a (post-2008 x experience) interaction.
    
    Replaces the original LR test as the primary formal test because:
      - The Wald test on the interaction has a proper chi-squared(1) null.
      - Sample weights are handled identically across periods.
      - Lambda is held fixed at the pooled optimum, isolating beta instability.
##############################################################################*/

di as text _newline "=========================================================="
di as text "    PART 2: CHOW-STYLE INTERACTION TEST"
di as text "=========================================================="

* --- Step 1: Load full data ---
use "${cleaned}\scf_final_grid.dta", clear

* --- Step 2: Verify experience_1 exists (lambda = 1.0 variable) ---
capture confirm variable experience_1
if _rc != 0 {
    di as error "ERROR: experience_1 not found in scf_final_grid.dta."
    di as error "Available experience variables starting with 1:"
    ds experience_1*
    di as error "Cannot proceed with Chow test."
    exit 111
}
di as text "  Confirmed: variable experience_1 exists (lambda = 1.0)"

* --- Step 3: Build implicate indicator and required transforms ---
capture drop implicate
gen implicate = mod(y1, 10)

capture drop age_sq
capture drop log_income_sq
capture drop log_liq_sq
capture drop married_d
gen age_sq        = age^2
gen log_income_sq = log_income^2
gen log_liq_sq    = log_liq^2
gen married_d     = (married == 1)

* --- Step 4: Construct post-2008 dummy and the interaction term ---
capture drop post2008
gen post2008 = (year >= 2010)
label var post2008 "Post-2008 indicator (=1 if year>=2010)"

capture drop expret_x_post
gen expret_x_post = experience_1 * post2008
label var expret_x_post "Experienced return x Post-2008"

* Note: post2008 main effect is absorbed by year fixed effects in $controls_part,
* so we do NOT include it separately.

* --- Step 5: Re-declare controls macro (in case running standalone) ---
global controls_part "log_income log_income_sq i.year#c.log_liq i.year#c.log_liq_sq i.age educ_hs educ_somecol educ_college married_d kids kids_sq race_white retired self_employed has_db_pension has_dc_pension i.year"

di as text _newline "  Sample sizes (per implicate):"
count if implicate == 1 & year <= 2007
di as text "    Pre-2008:  " r(N)
count if implicate == 1 & year >= 2010
di as text "    Post-2008: " r(N)
count if implicate == 1
di as text "    Total:     " r(N)

/*==============================================================================
    Run interaction probit on each implicate
==============================================================================*/

di as text _newline "--- Interaction probit, per implicate ---"

matrix b_main   = J(5, 1, .)
matrix v_main   = J(5, 1, .)
matrix b_inter  = J(5, 1, .)
matrix v_inter  = J(5, 1, .)

forvalues m = 1/5 {
    quietly probit stock_participation experience_1 expret_x_post ///
        $controls_part if implicate == `m' [pw=wgt], robust
    
    matrix b_main[`m', 1]  = _b[experience_1]
    matrix v_main[`m', 1]  = (_se[experience_1])^2
    matrix b_inter[`m', 1] = _b[expret_x_post]
    matrix v_inter[`m', 1] = (_se[expret_x_post])^2
    
    if `m' == 1 {
        est store chow_imp1
        local N_chow = e(N)
        
        quietly test expret_x_post = 0
        local wald_imp1 = r(chi2)
        local p_imp1    = r(p)
    }
    
    di as text "  Implicate `m':  beta_main = " %7.3f _b[experience_1] ///
        "  beta_inter = " %7.3f _b[expret_x_post] ///
        "  se(inter) = " %6.3f _se[expret_x_post]
}

di as text _newline "  Implicate-1 Wald test (interaction = 0): chi2(1) = " ///
    %6.2f `wald_imp1' "  p = " %6.4f `p_imp1'

/*==============================================================================
    Combine across implicates via Rubin's Rules
==============================================================================*/

mata {
    // Main effect (pre-2008 experience coefficient)
    b_main = st_matrix("b_main")
    v_main = st_matrix("v_main")
    b_main_bar = mean(b_main)
    W_main = mean(v_main)
    B_main = variance(b_main)
    V_main_total = W_main + (1 + 1/5) * B_main
    se_main_total = sqrt(V_main_total)
    
    st_local("b_main_rr",  strofreal(b_main_bar))
    st_local("se_main_rr", strofreal(se_main_total))
    st_local("t_main_rr",  strofreal(b_main_bar / se_main_total))
    
    // Interaction (post - pre)
    b_inter = st_matrix("b_inter")
    v_inter = st_matrix("v_inter")
    b_inter_bar = mean(b_inter)
    W_inter = mean(v_inter)
    B_inter = variance(b_inter)
    V_inter_total = W_inter + (1 + 1/5) * B_inter
    se_inter_total = sqrt(V_inter_total)
    
    st_local("b_inter_rr",  strofreal(b_inter_bar))
    st_local("se_inter_rr", strofreal(se_inter_total))
    st_local("t_inter_rr",  strofreal(b_inter_bar / se_inter_total))
    
    // Wald statistic for interaction = 0
    wald_rr = (b_inter_bar / se_inter_total)^2
    p_rr = chi2tail(1, wald_rr)
    st_local("wald_rr", strofreal(wald_rr))
    st_local("p_rr",    strofreal(p_rr))
    
    // Implied post-2008 coefficient
    b_post_implied = b_main_bar + b_inter_bar
    st_local("b_post_implied", strofreal(b_post_implied))
}

/*==============================================================================
    Display results
==============================================================================*/

di as text _newline "=========================================================="
di as text "    CHOW-STYLE INTERACTION TEST: RESULTS (Rubin's Rules)"
di as text "=========================================================="
di as text ""
di as text "  Pooled lambda used:           1.0"
di as text ""
di as text "  Main effect (pre-2008 beta):  " %7.3f real("`b_main_rr'")
di as text "    Standard error:             " %7.3f real("`se_main_rr'")
di as text "    t-statistic:                " %7.3f real("`t_main_rr'")
di as text ""
di as text "  Interaction (post - pre):     " %7.3f real("`b_inter_rr'")
di as text "    Standard error:             " %7.3f real("`se_inter_rr'")
di as text "    t-statistic:                " %7.3f real("`t_inter_rr'")
di as text ""
di as text "  Implied post-2008 beta:       " %7.3f real("`b_post_implied'")
di as text ""
di as text "  WALD TEST (H0: interaction = 0):"
di as text "    chi-squared(1) = " %7.3f real("`wald_rr'")
di as text "    p-value        = " %7.4f real("`p_rr'")
di as text ""
if real("`p_rr'") < 0.01 {
    di as text "  RESULT: Reject parameter stability at 1% level."
}
else if real("`p_rr'") < 0.05 {
    di as text "  RESULT: Reject parameter stability at 5% level."
}
else if real("`p_rr'") < 0.10 {
    di as text "  RESULT: Reject parameter stability at 10% level."
}
else {
    di as text "  RESULT: Cannot reject parameter stability."
}
di as text "=========================================================="

/*==============================================================================
    Export interaction probit (implicate 1) to RTF
==============================================================================*/

esttab chow_imp1 using "${output}\table3b_chow_interaction.rtf", ///
    cells(b(star fmt(3)) se(par fmt(3))) ///
    star(* 0.10 ** 0.05 *** 0.01) ///
    keep(experience_1 expret_x_post) ///
    stats(N r2_p, fmt(0 3) labels("Observations" "Pseudo R{superscript:2}")) ///
    label replace ///
    title("Table 3B: Chow-Style Test for Parameter Stability (Participation)") ///
    addnotes("Implicate 1 shown for illustration. Rubin's Rules estimates in text." ///
             "Main effect = pre-2008 experience coefficient." ///
             "Interaction = post-2008 minus pre-2008 difference." ///
             "Wald test on interaction (Rubin's Rules): chi2(1) = `wald_rr', p = `p_rr'." ///
             "Lambda fixed at pooled optimum = 1.0." ///
             "Robust standard errors. Year FE absorb post-2008 main effect." ///
             "*** p < 0.01, ** p < 0.05, * p < 0.10.")

di as text _newline "  Output: ${output}\table3b_chow_interaction.rtf"


/*##############################################################################
    PART 3: PLACEBO BREAK TESTS
##############################################################################*/

di as text _newline "=========================================================="
di as text "    PART 3: PLACEBO STRUCTURAL BREAK TESTS"
di as text "=========================================================="

local LR_2008 = `LR'
local p_2008  = `p_value'

local placebo_dates "1998 2001 2013"

foreach cutoff of local placebo_dates {
    
    di as text _newline "--- Placebo break at `cutoff' ---"
    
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
    
    local next_year = `cutoff' + 3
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
    
    local LR_placebo = -2 * (`ll_pooled' - (`best_ll_pre' + `best_ll_post'))
    local p_placebo = chi2tail(2, `LR_placebo')
    
    di as text "  Pre-`cutoff' optimal lambda:  " %3.1f `best_lam_pre' "  LL = " %12.2f `best_ll_pre'
    di as text "  Post-`cutoff' optimal lambda: " %3.1f `best_lam_post' "  LL = " %12.2f `best_ll_post'
    di as text "  LR statistic = " %8.2f `LR_placebo'
    di as text "  p-value = " %8.6f `p_placebo'
    
    local LR_`cutoff' = `LR_placebo'
    local p_`cutoff'  = `p_placebo'
}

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
##############################################################################*/

di as text _newline "=========================================================="
di as text "    PART 4: PRE/POST REGRESSIONS (Rubin's Rules)"
di as text "=========================================================="

use "${cleaned}\scf_final_grid.dta", clear
capture drop implicate
gen implicate = mod(y1, 10)


* Re-set period-specific lambdas (from Part 1 grid search)
local lam_pre = 1.2
local lam_post = 0.0



capture drop age_sq
capture drop log_income_sq
capture drop log_liq_sq
capture drop married_d
gen age_sq       = age^2
gen log_income_sq = log_income^2
gen log_liq_sq   = log_liq^2
gen married_d    = (married == 1)

local lam_pre_clean : di %3.1f `lam_pre'
local var_pre = subinstr("`lam_pre_clean'", ".", "_", .)
if `lam_pre' < 1 & `lam_pre' > 0 {
    local var_pre = "_`var_pre'"
}
if `lam_pre' == 0 {
    local var_pre = "0"
}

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

* --- Pre-2008 ---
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



* --- Post-2008 ---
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
    EXPORT — esttab with proper academic formatting
==============================================================================*/

esttab part_pre_imp1 part_post_imp1 using "${output}\table3_structural_break.rtf", ///
    cells(b(star fmt(3)) se(par fmt(3))) ///
    star(* 0.10 ** 0.05 *** 0.01) ///
    stats(N r2_p, fmt(0 3) labels("Observations" "Pseudo R{superscript:2}")) ///
    drop(*.year* *.age*) ///
    label replace ///
    title("Table 3: Structural Break in Experience Effect (Participation)") ///
    mtitles("Pre-2008 ({&lambda}=`lam_pre')" "Post-2008 ({&lambda}=`lam_post')") ///
    addnotes("Robust standard errors in parentheses. Year fixed effects included." ///
             "Rubin's Rules estimates reported in text." ///
             "LR test statistic: `LR' (p = `p_value')." ///
             "*** p < 0.01, ** p < 0.05, * p < 0.10.")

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
