/*==============================================================================
    BLOCK E: Robustness Checks
    
    Part 1: Account Split (Taxable vs Retirement participation)
            Tests whether experience effect operates differently for active
            brokerage decisions vs passive 401(k) auto-enrolment.
    
    Part 2: Excluding retirement accounts entirely
            Replicates baseline using only taxable equity.
    
    Uses lambda = 0.6 (pooled optimal from Block B).
    
    Requires: scf_final_grid.dta (from 3.2)
==============================================================================*/

clear all
set more off

global cleaned "C:\Users\chb26\OneDrive\Desktop\EME\Dataset\Cleaned"
global output  "C:\Users\chb26\OneDrive\Desktop\EME\Output\Modified"

capture mkdir "$output"

capture log close
log using "${output}\block_e.log", replace text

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

* Controls — no pct_liq_in_dc (mechanically linked to participation)
global controls_part "log_income log_income_sq i.year#c.log_liq i.year#c.log_liq_sq i.age educ_hs educ_somecol educ_college married_d kids kids_sq race_white retired self_employed has_db_pension has_dc_pension i.year"

* Quick check of account split variables
di as text "=== ACCOUNT SPLIT SUMMARY (implicate 1) ==="
summarize stock_participation taxable_participation retirement_participation ///
    if implicate == 1 [aw=wgt]

/*##############################################################################
    PART 1: ACCOUNT SPLIT — TAXABLE vs RETIREMENT PARTICIPATION
    
    Hypothesis: Experience effect should be STRONGER for taxable participation
    (active decisions) than for retirement participation (auto-enrolment).
    
    If auto-enrolment is diluting the experience effect post-2008, we should
    see: beta_taxable >> beta_retirement
##############################################################################*/

di as text _newline "=========================================================="
di as text "    PART 1: ACCOUNT SPLIT (Taxable vs Retirement)"
di as text "=========================================================="

* --- A. TOTAL participation (baseline, for comparison) ---
di as text _newline "--- A. Total Participation (baseline) ---"

matrix b_total = J(5, 1, .)
matrix v_total = J(5, 1, .)

forvalues m = 1/5 {
    quietly probit stock_participation experience_1 ///
        $controls_part if implicate == `m' [pw=wgt], robust
    
    matrix b_total[`m', 1] = _b[experience_1]
    matrix v_total[`m', 1] = (_se[experience_1])^2
    
    if `m' == 1 {
        est store total_imp1
        local N_total = e(N)
    }
}

mata {
    b = st_matrix("b_total")
    v = st_matrix("v_total")
    b_bar = mean(b)
    W = mean(v)
    B = variance(b)
    V_total = W + (1 + 1/5) * B
    se_total = sqrt(V_total)
    st_local("b_total_final", strofreal(b_bar))
    st_local("se_total_final", strofreal(se_total))
    st_local("t_total_final", strofreal(b_bar / se_total))
}

di as text "  Total: beta = `b_total_final'  se = `se_total_final'  t = `t_total_final'"

* --- B. TAXABLE participation ---
di as text _newline "--- B. Taxable Participation Only ---"

matrix b_tax = J(5, 1, .)
matrix v_tax = J(5, 1, .)

forvalues m = 1/5 {
    quietly probit taxable_participation experience_1 ///
        $controls_part if implicate == `m' [pw=wgt], robust
    
    matrix b_tax[`m', 1] = _b[experience_1]
    matrix v_tax[`m', 1] = (_se[experience_1])^2
    
    if `m' == 1 {
        est store taxable_imp1
        local N_tax = e(N)
    }
    
    di as text "  Implicate `m': beta = " %7.3f _b[experience_1] ///
        "  se = " %6.3f _se[experience_1]
}

mata {
    b = st_matrix("b_tax")
    v = st_matrix("v_tax")
    b_bar = mean(b)
    W = mean(v)
    B = variance(b)
    V_total = W + (1 + 1/5) * B
    se_total = sqrt(V_total)
    st_local("b_tax_final", strofreal(b_bar))
    st_local("se_tax_final", strofreal(se_total))
    st_local("t_tax_final", strofreal(b_bar / se_total))
}

di as text _newline "  Taxable: beta = `b_tax_final'  se = `se_tax_final'  t = `t_tax_final'"

* --- C. RETIREMENT participation ---
di as text _newline "--- C. Retirement Participation Only ---"

matrix b_ret = J(5, 1, .)
matrix v_ret = J(5, 1, .)

forvalues m = 1/5 {
    quietly probit retirement_participation experience_1 ///
        $controls_part if implicate == `m' [pw=wgt], robust
    
    matrix b_ret[`m', 1] = _b[experience_1]
    matrix v_ret[`m', 1] = (_se[experience_1])^2
    
    if `m' == 1 {
        est store retire_imp1
        local N_ret = e(N)
    }
    
    di as text "  Implicate `m': beta = " %7.3f _b[experience_1] ///
        "  se = " %6.3f _se[experience_1]
}

mata {
    b = st_matrix("b_ret")
    v = st_matrix("v_ret")
    b_bar = mean(b)
    W = mean(v)
    B = variance(b)
    V_total = W + (1 + 1/5) * B
    se_total = sqrt(V_total)
    st_local("b_ret_final", strofreal(b_bar))
    st_local("se_ret_final", strofreal(se_total))
    st_local("t_ret_final", strofreal(b_bar / se_total))
}

di as text _newline "  Retirement: beta = `b_ret_final'  se = `se_ret_final'  t = `t_ret_final'"

/*##############################################################################
    PART 2: ACCOUNT SPLIT — PRE/POST 2008
    
    Does the experience effect on taxable participation survive post-2008
    even though total participation effect weakened?
##############################################################################*/

di as text _newline "=========================================================="
di as text "    PART 2: ACCOUNT SPLIT x PRE/POST 2008"
di as text "=========================================================="

* --- Taxable Pre-2008 ---
di as text _newline "--- Taxable Pre-2008 ---"

matrix b_tax_pre = J(5, 1, .)
matrix v_tax_pre = J(5, 1, .)

forvalues m = 1/5 {
    quietly probit taxable_participation experience_1 ///
        $controls_part if implicate == `m' & year <= 2007 [pw=wgt], robust
    
    matrix b_tax_pre[`m', 1] = _b[experience_1]
    matrix v_tax_pre[`m', 1] = (_se[experience_1])^2
    
    if `m' == 1 {
        est store tax_pre_imp1
        local N_tax_pre = e(N)
    }
}

mata {
    b = st_matrix("b_tax_pre")
    v = st_matrix("v_tax_pre")
    b_bar = mean(b)
    W = mean(v)
    B = variance(b)
    V_total = W + (1 + 1/5) * B
    st_local("b_tax_pre_final", strofreal(b_bar))
    st_local("se_tax_pre_final", strofreal(sqrt(V_total)))
    st_local("t_tax_pre_final", strofreal(b_bar / sqrt(V_total)))
}

di as text "  Taxable Pre-2008: beta = `b_tax_pre_final'  se = `se_tax_pre_final'  t = `t_tax_pre_final'"

* --- Taxable Post-2008 ---
di as text _newline "--- Taxable Post-2008 ---"

matrix b_tax_post = J(5, 1, .)
matrix v_tax_post = J(5, 1, .)

forvalues m = 1/5 {
    quietly probit taxable_participation experience_1 ///
        $controls_part if implicate == `m' & year >= 2010 [pw=wgt], robust
    
    matrix b_tax_post[`m', 1] = _b[experience_1]
    matrix v_tax_post[`m', 1] = (_se[experience_1])^2
    
    if `m' == 1 {
        est store tax_post_imp1
        local N_tax_post = e(N)
    }
}

mata {
    b = st_matrix("b_tax_post")
    v = st_matrix("v_tax_post")
    b_bar = mean(b)
    W = mean(v)
    B = variance(b)
    V_total = W + (1 + 1/5) * B
    st_local("b_tax_post_final", strofreal(b_bar))
    st_local("se_tax_post_final", strofreal(sqrt(V_total)))
    st_local("t_tax_post_final", strofreal(b_bar / sqrt(V_total)))
}

di as text "  Taxable Post-2008: beta = `b_tax_post_final'  se = `se_tax_post_final'  t = `t_tax_post_final'"

* --- Retirement Pre-2008 ---
di as text _newline "--- Retirement Pre-2008 ---"

matrix b_ret_pre = J(5, 1, .)
matrix v_ret_pre = J(5, 1, .)

forvalues m = 1/5 {
    quietly probit retirement_participation experience_1 ///
        $controls_part if implicate == `m' & year <= 2007 [pw=wgt], robust
    
    matrix b_ret_pre[`m', 1] = _b[experience_1]
    matrix v_ret_pre[`m', 1] = (_se[experience_1])^2
    
    if `m' == 1 {
        est store ret_pre_imp1
        local N_ret_pre = e(N)
    }
}

mata {
    b = st_matrix("b_ret_pre")
    v = st_matrix("v_ret_pre")
    b_bar = mean(b)
    W = mean(v)
    B = variance(b)
    V_total = W + (1 + 1/5) * B
    st_local("b_ret_pre_final", strofreal(b_bar))
    st_local("se_ret_pre_final", strofreal(sqrt(V_total)))
    st_local("t_ret_pre_final", strofreal(b_bar / sqrt(V_total)))
}

di as text "  Retirement Pre-2008: beta = `b_ret_pre_final'  se = `se_ret_pre_final'  t = `t_ret_pre_final'"

* --- Retirement Post-2008 ---
di as text _newline "--- Retirement Post-2008 ---"

matrix b_ret_post = J(5, 1, .)
matrix v_ret_post = J(5, 1, .)

forvalues m = 1/5 {
    quietly probit retirement_participation experience_1 ///
        $controls_part if implicate == `m' & year >= 2010 [pw=wgt], robust
    
    matrix b_ret_post[`m', 1] = _b[experience_1]
    matrix v_ret_post[`m', 1] = (_se[experience_1])^2
    
    if `m' == 1 {
        est store ret_post_imp1
        local N_ret_post = e(N)
    }
}

mata {
    b = st_matrix("b_ret_post")
    v = st_matrix("v_ret_post")
    b_bar = mean(b)
    W = mean(v)
    B = variance(b)
    V_total = W + (1 + 1/5) * B
    st_local("b_ret_post_final", strofreal(b_bar))
    st_local("se_ret_post_final", strofreal(sqrt(V_total)))
    st_local("t_ret_post_final", strofreal(b_bar / sqrt(V_total)))
}

di as text "  Retirement Post-2008: beta = `b_ret_post_final'  se = `se_ret_post_final'  t = `t_ret_post_final'"

/*==============================================================================
    SUMMARY TABLES
==============================================================================*/

di as text _newline "=========================================================="
di as text "    TABLE 5: ACCOUNT SPLIT — EXPERIENCE EFFECT BY ACCOUNT TYPE"
di as text "    (Probit, lambda=1, Rubin's Rules)"
di as text "=========================================================="
di as text ""
di as text "                      Total          Taxable        Retirement"
di as text "-------------------------------------------------------------------"
di as text "POOLED"
di as text "  beta               " %7.3f = real("`b_total_final'") "        " %7.3f = real("`b_tax_final'") "        " %7.3f = real("`b_ret_final'")
di as text "  se                (" %5.3f = real("`se_total_final'") ")      (" %5.3f = real("`se_tax_final'") ")      (" %5.3f = real("`se_ret_final'") ")"
di as text "  t                  " %7.2f = real("`t_total_final'") "        " %7.2f = real("`t_tax_final'") "        " %7.2f = real("`t_ret_final'")
di as text "  N                  " %6.0f `N_total' "         " %6.0f `N_tax' "         " %6.0f `N_ret'
di as text ""
di as text "PRE-2008"
di as text "  beta                              " %7.3f = real("`b_tax_pre_final'") "        " %7.3f = real("`b_ret_pre_final'")
di as text "  se                               (" %5.3f = real("`se_tax_pre_final'") ")      (" %5.3f = real("`se_ret_pre_final'") ")"
di as text "  t                                 " %7.2f = real("`t_tax_pre_final'") "        " %7.2f = real("`t_ret_pre_final'")
di as text ""
di as text "POST-2008"
di as text "  beta                              " %7.3f = real("`b_tax_post_final'") "        " %7.3f = real("`b_ret_post_final'")
di as text "  se                               (" %5.3f = real("`se_tax_post_final'") ")      (" %5.3f = real("`se_ret_post_final'") ")"
di as text "  t                                 " %7.2f = real("`t_tax_post_final'") "        " %7.2f = real("`t_ret_post_final'")
di as text "-------------------------------------------------------------------"
di as text "Controls and year FE: same as Table 2"
di as text "=========================================================="

/*==============================================================================
    EXPORT
==============================================================================*/

* Pooled account split
esttab total_imp1 taxable_imp1 retire_imp1 using "${output}\table5_account_split_pooled.rtf", ///
    cells(b(star fmt(3)) se(par fmt(3))) ///
    star(* 0.10 ** 0.05 *** 0.01) ///
    stats(N r2_p, fmt(0 3) labels("Observations" "Pseudo R²")) ///
    drop(*.year* *.age*) ///
    label replace ///
    title("Table 5a: Experience Effect by Account Type (Pooled)") ///
    mtitles("Total" "Taxable" "Retirement") ///
    addnotes("Robust SE. Year FE included." ///
             "All use lambda=1. Rubin's Rules in text." ///
             "*** p<0.01, ** p<0.05, * p<0.10")

* Pre/post account split
esttab tax_pre_imp1 tax_post_imp1 ret_pre_imp1 ret_post_imp1 ///
    using "${output}\table5_account_split_prepost.rtf", ///
    cells(b(star fmt(3)) se(par fmt(3))) ///
    star(* 0.10 ** 0.05 *** 0.01) ///
    stats(N r2_p, fmt(0 3) labels("Observations" "Pseudo R²")) ///
    drop(*.year* *.age*) ///
    label replace ///
    title("Table 5b: Account Split x Pre/Post 2008") ///
    mtitles("Tax Pre" "Tax Post" "Ret Pre" "Ret Post") ///
    addnotes("Robust SE. Year FE included." ///
             "All use lambda=1. Rubin's Rules in text." ///
             "*** p<0.01, ** p<0.05, * p<0.10")

/*==============================================================================
    SUMMARY
==============================================================================*/

di as text _newline "=========================================================="
di as text "    BLOCK E COMPLETE"
di as text "=========================================================="
di as text ""
di as text "Tables: ${output}\table5_account_split_pooled.rtf"
di as text "        ${output}\table5_account_split_prepost.rtf"
di as text ""
di as text "ALL BLOCKS (A-E) NOW COMPLETE."
di as text "=========================================================="

log close
