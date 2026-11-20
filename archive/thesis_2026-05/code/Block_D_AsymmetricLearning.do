/*==============================================================================
    BLOCK D: Asymmetric Learning (Gains vs Losses)
    
    Tests whether negative return experiences have a stronger effect on
    participation than positive return experiences (loss aversion).
    
    Part 1: Baseline asymmetric regression (pooled sample)
    Part 2: Wald test for |beta_losses| > |beta_gains|
    Part 3: Pre/post 2008 asymmetric comparison
    
    Uses lambda = 0.6 (pooled optimal from Block B) for the weighting function.
    experience_pos and experience_neg were pre-calculated in 3.2.
    
    Requires: scf_final_grid.dta (from 3.2)
==============================================================================*/

clear all
set more off

global cleaned "C:\Users\chb26\OneDrive\Desktop\EME\Dataset\Cleaned"
global output  "C:\Users\chb26\OneDrive\Desktop\EME\Output"

capture mkdir "$output"

capture log close
log using "${output}\block_d.log", replace text

/*==============================================================================
    Load Data and Prepare Variables
==============================================================================*/

use "${cleaned}\scf_final_grid.dta", clear

capture drop implicate
gen implicate = mod(y1, 10)

capture drop age_sq log_income_sq log_liq_sq married_d
gen age_sq       = age^2
gen log_income_sq = log_income^2
gen log_liq_sq   = log_liq^2
gen married_d    = (married == 1)

* Controls (participation specification — no pct_liq_in_dc)
global controls_part "log_income log_income_sq log_liq log_liq_sq age age_sq educ_hs educ_somecol educ_college married_d kids kids_sq race_white retired self_employed has_db_pension has_dc_pension i.year"

* Verify asymmetric experience variables exist at lambda = 0.6
* Lambda 0.6 -> Stata variable names use double underscore: __6
confirm variable experience_pos__6
confirm variable experience_neg__6

di as text "experience_pos__6 and experience_neg__6 confirmed."

* Quick summary of the asymmetric variables
summarize experience__6 experience_pos__6 experience_neg__6 if implicate == 1

/*##############################################################################
    PART 1: ASYMMETRIC REGRESSION (Rubin's Rules)
    
    Instead of one experience variable, we enter gains and losses separately:
    P(participation) = Phi(a + beta_gains * A+ + beta_losses * A- + controls)
    
    If loss aversion holds: |beta_losses| > |beta_gains|
##############################################################################*/

di as text _newline "=========================================================="
di as text "    PART 1: ASYMMETRIC LEARNING (Gains vs Losses)"
di as text "=========================================================="

* --- Symmetric baseline for comparison (Rubin's Rules) ---
di as text _newline "--- Symmetric Baseline (lambda=0.6) ---"

matrix b_sym = J(5, 1, .)
matrix v_sym = J(5, 1, .)

forvalues m = 1/5 {
    quietly probit stock_participation experience__6 ///
        $controls_part if implicate == `m' [pw=wgt], robust
    
    matrix b_sym[`m', 1] = _b[experience__6]
    matrix v_sym[`m', 1] = (_se[experience__6])^2
    
    if `m' == 1 {
        est store sym_imp1
        local N_sym = e(N)
        local ll_sym = e(ll)
    }
}

mata {
    b = st_matrix("b_sym")
    v = st_matrix("v_sym")
    b_bar = mean(b)
    W = mean(v)
    B = variance(b)
    V_total = W + (1 + 1/5) * B
    se_total = sqrt(V_total)
    st_local("b_sym_final", strofreal(b_bar))
    st_local("se_sym_final", strofreal(se_total))
    st_local("t_sym_final", strofreal(b_bar / se_total))
}

di as text "  Symmetric: beta = `b_sym_final'  se = `se_sym_final'  t = `t_sym_final'"

* --- Asymmetric model (Rubin's Rules) ---
di as text _newline "--- Asymmetric Model (Gains + Losses separately) ---"

matrix b_gains = J(5, 1, .)
matrix v_gains = J(5, 1, .)
matrix b_losses = J(5, 1, .)
matrix v_losses = J(5, 1, .)

forvalues m = 1/5 {
    quietly probit stock_participation experience_pos__6 experience_neg__6 ///
        $controls_part if implicate == `m' [pw=wgt], robust
    
    matrix b_gains[`m', 1]  = _b[experience_pos__6]
    matrix v_gains[`m', 1]  = (_se[experience_pos__6])^2
    matrix b_losses[`m', 1] = _b[experience_neg__6]
    matrix v_losses[`m', 1] = (_se[experience_neg__6])^2
    
    if `m' == 1 {
        est store asym_imp1
        local N_asym = e(N)
        local ll_asym = e(ll)
    }
    
    di as text "  Implicate `m': beta_gains = " %7.3f _b[experience_pos__6] ///
        "  beta_losses = " %7.3f _b[experience_neg__6]
}

* Rubin's Rules for gains
mata {
    b = st_matrix("b_gains")
    v = st_matrix("v_gains")
    b_bar = mean(b)
    W = mean(v)
    B = variance(b)
    V_total = W + (1 + 1/5) * B
    se_total = sqrt(V_total)
    st_local("b_gains_final", strofreal(b_bar))
    st_local("se_gains_final", strofreal(se_total))
    st_local("t_gains_final", strofreal(b_bar / se_total))
}

* Rubin's Rules for losses
mata {
    b = st_matrix("b_losses")
    v = st_matrix("v_losses")
    b_bar = mean(b)
    W = mean(v)
    B = variance(b)
    V_total = W + (1 + 1/5) * B
    se_total = sqrt(V_total)
    st_local("b_losses_final", strofreal(b_bar))
    st_local("se_losses_final", strofreal(se_total))
    st_local("t_losses_final", strofreal(b_bar / se_total))
}

di as text _newline "  RUBIN'S RULES:"
di as text "    beta_gains  = `b_gains_final'  se = `se_gains_final'  t = `t_gains_final'"
di as text "    beta_losses = `b_losses_final'  se = `se_losses_final'  t = `t_losses_final'"

/*##############################################################################
    PART 2: WALD TEST FOR ASYMMETRY
    
    H0: |beta_losses| = |beta_gains|  (symmetric learning)
    HA: |beta_losses| > |beta_gains|  (loss aversion)
    
    We run this on implicate 1 since Stata's test command works on stored 
    estimates. The Rubin's Rules estimates give the headline numbers.
##############################################################################*/

di as text _newline "=========================================================="
di as text "    PART 2: WALD TEST FOR ASYMMETRY"
di as text "=========================================================="

* Re-estimate on implicate 1 for the Wald test
quietly probit stock_participation experience_pos__6 experience_neg__6 ///
    $controls_part if implicate == 1 [pw=wgt], robust

* Test 1: Are gains and losses coefficients jointly different from zero?
di as text _newline "--- Joint significance of gains and losses ---"
test experience_pos__6 experience_neg__6

* Test 2: Are gains and losses coefficients equal?
* H0: beta_gains = beta_losses
di as text _newline "--- Test: beta_gains = beta_losses ---"
test experience_pos__6 = experience_neg__6

* Test 3: Is the absolute value of losses bigger?
* Since both coefficients should be positive (positive gains help, 
* negative losses hurt), we test whether the loss coefficient
* is larger in magnitude.
* Note: The sign of beta_losses depends on how losses are coded.
* In our data, experience_neg is the weighted average of negative returns
* (a negative number). So a NEGATIVE beta_losses means losses reduce
* participation (as expected). We want |beta_losses| > beta_gains.

di as text _newline "--- Coefficient comparison ---"
di as text "  beta_gains  = " %8.3f _b[experience_pos__6]
di as text "  beta_losses = " %8.3f _b[experience_neg__6]
di as text ""
di as text "  Interpretation:"
di as text "  experience_pos__6 = weighted avg of positive-year returns (positive number)"
di as text "  experience_neg__6 = weighted avg of negative-year returns (negative number)"
di as text ""
di as text "  Both coefficients should be POSITIVE if experience drives participation:"
di as text "    Higher gains experience → more participation (beta_gains > 0)"
di as text "    Less negative loss experience → more participation (beta_losses > 0,"
di as text "    because experience_neg is negative, so higher = less bad)"
di as text ""
di as text "  Loss aversion: beta_losses > beta_gains"
di as text "  (losses remembered more strongly than gains)"

/*##############################################################################
    PART 3: PRE/POST 2008 ASYMMETRIC COMPARISON
    
    Did the asymmetry change after the crisis?
##############################################################################*/

di as text _newline "=========================================================="
di as text "    PART 3: PRE/POST 2008 ASYMMETRIC COMPARISON"
di as text "=========================================================="

* --- Pre-2008 ---
di as text _newline "--- Pre-2008 Asymmetric ---"

matrix b_gains_pre = J(5, 1, .)
matrix b_losses_pre = J(5, 1, .)
matrix v_gains_pre = J(5, 1, .)
matrix v_losses_pre = J(5, 1, .)

forvalues m = 1/5 {
    quietly probit stock_participation experience_pos__6 experience_neg__6 ///
        $controls_part if implicate == `m' & year <= 2007 [pw=wgt], robust
    
    matrix b_gains_pre[`m', 1]  = _b[experience_pos__6]
    matrix v_gains_pre[`m', 1]  = (_se[experience_pos__6])^2
    matrix b_losses_pre[`m', 1] = _b[experience_neg__6]
    matrix v_losses_pre[`m', 1] = (_se[experience_neg__6])^2
    
    if `m' == 1 {
        est store asym_pre_imp1
        local N_asym_pre = e(N)
    }
}

mata {
    b = st_matrix("b_gains_pre")
    v = st_matrix("v_gains_pre")
    b_bar = mean(b)
    W = mean(v)
    B = variance(b)
    V_total = W + (1 + 1/5) * B
    st_local("b_gains_pre_final", strofreal(b_bar))
    st_local("se_gains_pre_final", strofreal(sqrt(V_total)))
}

mata {
    b = st_matrix("b_losses_pre")
    v = st_matrix("v_losses_pre")
    b_bar = mean(b)
    W = mean(v)
    B = variance(b)
    V_total = W + (1 + 1/5) * B
    st_local("b_losses_pre_final", strofreal(b_bar))
    st_local("se_losses_pre_final", strofreal(sqrt(V_total)))
}

di as text "  Pre-2008 gains:  beta = `b_gains_pre_final'  se = `se_gains_pre_final'"
di as text "  Pre-2008 losses: beta = `b_losses_pre_final'  se = `se_losses_pre_final'"

* --- Post-2008 ---
di as text _newline "--- Post-2008 Asymmetric ---"

matrix b_gains_post = J(5, 1, .)
matrix b_losses_post = J(5, 1, .)
matrix v_gains_post = J(5, 1, .)
matrix v_losses_post = J(5, 1, .)

forvalues m = 1/5 {
    quietly probit stock_participation experience_pos__6 experience_neg__6 ///
        $controls_part if implicate == `m' & year >= 2010 [pw=wgt], robust
    
    matrix b_gains_post[`m', 1]  = _b[experience_pos__6]
    matrix v_gains_post[`m', 1]  = (_se[experience_pos__6])^2
    matrix b_losses_post[`m', 1] = _b[experience_neg__6]
    matrix v_losses_post[`m', 1] = (_se[experience_neg__6])^2
    
    if `m' == 1 {
        est store asym_post_imp1
        local N_asym_post = e(N)
    }
}

mata {
    b = st_matrix("b_gains_post")
    v = st_matrix("v_gains_post")
    b_bar = mean(b)
    W = mean(v)
    B = variance(b)
    V_total = W + (1 + 1/5) * B
    st_local("b_gains_post_final", strofreal(b_bar))
    st_local("se_gains_post_final", strofreal(sqrt(V_total)))
}

mata {
    b = st_matrix("b_losses_post")
    v = st_matrix("v_losses_post")
    b_bar = mean(b)
    W = mean(v)
    B = variance(b)
    V_total = W + (1 + 1/5) * B
    st_local("b_losses_post_final", strofreal(b_bar))
    st_local("se_losses_post_final", strofreal(sqrt(V_total)))
}

di as text "  Post-2008 gains:  beta = `b_gains_post_final'  se = `se_gains_post_final'"
di as text "  Post-2008 losses: beta = `b_losses_post_final'  se = `se_losses_post_final'"

/*==============================================================================
    SUMMARY TABLE
==============================================================================*/

di as text _newline "=========================================================="
di as text "    TABLE 4: ASYMMETRIC LEARNING (Gains vs Losses)"
di as text "    Stock Market Participation (Probit, lambda=0.6)"
di as text "=========================================================="
di as text ""
di as text "                      Pooled         Pre-2008        Post-2008"
di as text "-------------------------------------------------------------------"
di as text "Symmetric beta       " %7.3f = real("`b_sym_final'")
di as text "                    (" %5.3f = real("`se_sym_final'") ")"
di as text ""
di as text "beta_gains           " %7.3f = real("`b_gains_final'") "        " %7.3f = real("`b_gains_pre_final'") "        " %7.3f = real("`b_gains_post_final'")
di as text "                    (" %5.3f = real("`se_gains_final'") ")      (" %5.3f = real("`se_gains_pre_final'") ")      (" %5.3f = real("`se_gains_post_final'") ")"
di as text ""
di as text "beta_losses          " %7.3f = real("`b_losses_final'") "        " %7.3f = real("`b_losses_pre_final'") "        " %7.3f = real("`b_losses_post_final'")
di as text "                    (" %5.3f = real("`se_losses_final'") ")      (" %5.3f = real("`se_losses_pre_final'") ")      (" %5.3f = real("`se_losses_post_final'") ")"
di as text ""
di as text "N (per implicate)    " %6.0f `N_asym' "         " %6.0f `N_asym_pre' "         " %6.0f `N_asym_post'
di as text "-------------------------------------------------------------------"
di as text "Controls and year FE: same as Table 2"
di as text "Rubin's Rules (5 implicates), SCF weights, robust SE"
di as text "=========================================================="

/*==============================================================================
    EXPORT TABLES
==============================================================================*/

* Pooled: symmetric vs asymmetric side by side
esttab sym_imp1 asym_imp1 using "${output}\table4_asymmetric_pooled.rtf", ///
    cells(b(star fmt(3)) se(par fmt(3))) ///
    star(* 0.10 ** 0.05 *** 0.01) ///
    stats(N r2_p, fmt(0 3) labels("Observations" "Pseudo R²")) ///
    drop(*.year*) ///
    label replace ///
    title("Table 4a: Symmetric vs Asymmetric Experience Effect (Pooled)") ///
    mtitles("Symmetric" "Asymmetric (Gains+Losses)") ///
    addnotes("Robust SE. Year FE included." ///
             "Rubin's Rules estimates reported in text." ///
             "*** p<0.01, ** p<0.05, * p<0.10")

* Pre vs post asymmetric
esttab asym_pre_imp1 asym_post_imp1 using "${output}\table4_asymmetric_prepost.rtf", ///
    cells(b(star fmt(3)) se(par fmt(3))) ///
    star(* 0.10 ** 0.05 *** 0.01) ///
    stats(N r2_p, fmt(0 3) labels("Observations" "Pseudo R²")) ///
    drop(*.year*) ///
    label replace ///
    title("Table 4b: Asymmetric Experience Effect Pre vs Post 2008") ///
    mtitles("Pre-2008" "Post-2008") ///
    addnotes("Robust SE. Year FE included." ///
             "Rubin's Rules estimates reported in text." ///
             "*** p<0.01, ** p<0.05, * p<0.10")

/*==============================================================================
    SUMMARY
==============================================================================*/

di as text _newline "=========================================================="
di as text "    BLOCK D COMPLETE"
di as text "=========================================================="
di as text ""
di as text "Tables: ${output}\table4_asymmetric_pooled.rtf"
di as text "        ${output}\table4_asymmetric_prepost.rtf"
di as text ""
di as text "NEXT: Run Block E (Robustness — Account Split)"
di as text "=========================================================="

log close