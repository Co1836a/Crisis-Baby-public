/*==============================================================================
    RA-10 (UPDATED): Drop DC Pension Robustness Check
    
    Updated: output path -> \Output\Modified
    Controls, lambdas already FM-corrected in original.
    
    Uses: lambda = 1.0 (pooled), 1.2 (pre-2008), 0.0 (post-2008)
    Requires: scf_final_grid.dta
==============================================================================*/

clear all
set more off

global cleaned "C:\Users\chb26\OneDrive\Desktop\EME\Dataset\Cleaned"
global output  "C:\Users\chb26\OneDrive\Desktop\EME\Output\Modified"
capture mkdir "$output"

log using "${output}\RA_10.log", replace text

use "${cleaned}\scf_final_grid.dta", clear
capture drop implicate
gen implicate = mod(y1, 10)
capture drop log_income_sq log_liq_sq married_d
gen log_income_sq = log_income^2
gen log_liq_sq    = log_liq^2
gen married_d     = (married == 1)

global controls_with_dc "log_income log_income_sq i.year#c.log_liq i.year#c.log_liq_sq i.age educ_hs educ_somecol educ_college married_d kids kids_sq race_white retired self_employed has_db_pension has_dc_pension i.year"
global controls_no_dc "log_income log_income_sq i.year#c.log_liq i.year#c.log_liq_sq i.age educ_hs educ_somecol educ_college married_d kids kids_sq race_white retired self_employed has_db_pension i.year"

di as text _newline "=========================================================="
di as text "    RA-10: DROP DC PENSION ROBUSTNESS"
di as text "=========================================================="

* --- WITH DC pension (baseline) ---
di as text _newline "--- Pooled: WITH has_dc_pension (baseline, lambda=1.0) ---"
matrix b_with = J(5, 1, .)
matrix v_with = J(5, 1, .)
forvalues m = 1/5 {
    quietly probit stock_participation experience_1 ///
        $controls_with_dc if implicate == `m' [pw=wgt], robust
    matrix b_with[`m', 1] = _b[experience_1]
    matrix v_with[`m', 1] = (_se[experience_1])^2
    if `m' == 1 {
        est store pooled_with_dc
        local N_with = e(N)
    }
}
mata {
    b = st_matrix("b_with"); v = st_matrix("v_with")
    b_bar = mean(b); W = mean(v); B = variance(b)
    V_total = W + (1 + 1/5) * B; se_total = sqrt(V_total)
    st_local("b_with_final", strofreal(b_bar))
    st_local("se_with_final", strofreal(se_total))
    st_local("t_with_final", strofreal(b_bar / se_total))
}
di as text "  WITH DC:    beta = `b_with_final'  se = `se_with_final'  t = `t_with_final'"

* --- WITHOUT DC pension ---
di as text _newline "--- Pooled: WITHOUT has_dc_pension (lambda=1.0) ---"
matrix b_no = J(5, 1, .)
matrix v_no = J(5, 1, .)
forvalues m = 1/5 {
    quietly probit stock_participation experience_1 ///
        $controls_no_dc if implicate == `m' [pw=wgt], robust
    matrix b_no[`m', 1] = _b[experience_1]
    matrix v_no[`m', 1] = (_se[experience_1])^2
    if `m' == 1 {
        est store pooled_no_dc
        local N_no = e(N)
    }
}
mata {
    b = st_matrix("b_no"); v = st_matrix("v_no")
    b_bar = mean(b); W = mean(v); B = variance(b)
    V_total = W + (1 + 1/5) * B; se_total = sqrt(V_total)
    st_local("b_no_final", strofreal(b_bar))
    st_local("se_no_final", strofreal(se_total))
    st_local("t_no_final", strofreal(b_bar / se_total))
}
di as text "  WITHOUT DC: beta = `b_no_final'  se = `se_no_final'  t = `t_no_final'"

* --- Pre-2008 without DC (lambda = 1.2) ---
di as text _newline "--- Pre-2008: WITHOUT has_dc_pension (lambda=1.2) ---"
matrix b_pre_no = J(5, 1, .)
matrix v_pre_no = J(5, 1, .)
forvalues m = 1/5 {
    quietly probit stock_participation experience_1_2 ///
        $controls_no_dc if implicate == `m' & year <= 2007 [pw=wgt], robust
    matrix b_pre_no[`m', 1] = _b[experience_1_2]
    matrix v_pre_no[`m', 1] = (_se[experience_1_2])^2
    if `m' == 1 {
        est store pre_no_dc
        local N_pre_no = e(N)
    }
}
mata {
    b = st_matrix("b_pre_no"); v = st_matrix("v_pre_no")
    b_bar = mean(b); W = mean(v); B = variance(b)
    V_total = W + (1 + 1/5) * B; se_total = sqrt(V_total)
    st_local("b_pre_no_final", strofreal(b_bar))
    st_local("se_pre_no_final", strofreal(se_total))
    st_local("t_pre_no_final", strofreal(b_bar / se_total))
}
di as text "  Pre-2008 no DC: beta = `b_pre_no_final'  se = `se_pre_no_final'  t = `t_pre_no_final'"

* --- Post-2008 without DC (lambda = 0.0) ---
di as text _newline "--- Post-2008: WITHOUT has_dc_pension (lambda=0.0) ---"
matrix b_post_no = J(5, 1, .)
matrix v_post_no = J(5, 1, .)
forvalues m = 1/5 {
    quietly probit stock_participation experience_0 ///
        $controls_no_dc if implicate == `m' & year >= 2010 [pw=wgt], robust
    matrix b_post_no[`m', 1] = _b[experience_0]
    matrix v_post_no[`m', 1] = (_se[experience_0])^2
    if `m' == 1 {
        est store post_no_dc
        local N_post_no = e(N)
    }
}
mata {
    b = st_matrix("b_post_no"); v = st_matrix("v_post_no")
    b_bar = mean(b); W = mean(v); B = variance(b)
    V_total = W + (1 + 1/5) * B; se_total = sqrt(V_total)
    st_local("b_post_no_final", strofreal(b_bar))
    st_local("se_post_no_final", strofreal(se_total))
    st_local("t_post_no_final", strofreal(b_bar / se_total))
}
di as text "  Post-2008 no DC: beta = `b_post_no_final'  se = `se_post_no_final'  t = `t_post_no_final'"

di as text _newline "=========================================================="
di as text "    RA-10 SUMMARY"
di as text "=========================================================="
di as text ""
di as text "  Specification            beta         se          t"
di as text "  ---------------------------------------------------------------"
di as text "  Pooled WITH DC          " %7.3f = real("`b_with_final'") "      " %7.3f = real("`se_with_final'") "      " %5.2f = real("`t_with_final'")
di as text "  Pooled WITHOUT DC       " %7.3f = real("`b_no_final'") "      " %7.3f = real("`se_no_final'") "      " %5.2f = real("`t_no_final'")
di as text ""
di as text "  Pre-2008 WITHOUT DC     " %7.3f = real("`b_pre_no_final'") "      " %7.3f = real("`se_pre_no_final'") "      " %5.2f = real("`t_pre_no_final'")
di as text "  Post-2008 WITHOUT DC    " %7.3f = real("`b_post_no_final'") "      " %7.3f = real("`se_post_no_final'") "      " %5.2f = real("`t_post_no_final'")
di as text "  ---------------------------------------------------------------"

esttab pooled_with_dc pooled_no_dc using "${output}\ra10_dc_pension_robustness.rtf", ///
    cells(b(star fmt(3)) se(par fmt(3))) ///
    star(* 0.10 ** 0.05 *** 0.01) ///
    stats(N r2_p, fmt(0 3) labels("Observations" "Pseudo R²")) ///
    drop(*.year* *.age*) ///
    label replace ///
    title("RA-10: DC Pension Robustness (Participation Probit, lambda=1.0)") ///
    mtitles("With DC Pension" "Without DC Pension") ///
    addnotes("Robust SE. Year FE and age dummies included." ///
             "*** p<0.01, ** p<0.05, * p<0.10")

			 
log close