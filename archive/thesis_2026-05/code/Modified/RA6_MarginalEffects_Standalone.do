/*==============================================================================
    RA-6 (STANDALONE): Average Marginal Effects for All Probit Models
    
    Computes AMEs with Rubin's Rules and exports tables that include 
    both the probit coefficient AND the AME as separate rows.
    
    Covers:
      - Table 2: Baseline (participation, risk tolerance)
      - Table 3: Pre/Post 2008 participation
      - Table 5a: Account split pooled
      - Table 5b: Account split pre/post
    
    No AME needed for OLS (risky share) — coefficients are directly 
    interpretable.
    
    Uses FM-corrected specification throughout.
    Requires: scf_final_grid.dta
==============================================================================*/

clear all
set more off

global cleaned "C:\Users\chb26\OneDrive\Desktop\EME\Dataset\Cleaned"
global output  "C:\Users\chb26\OneDrive\Desktop\EME\Output\Modified"
capture mkdir "$output"

log using "${output}\RA_6.log", replace text


use "${cleaned}\scf_final_grid.dta", clear

capture drop implicate
gen implicate = mod(y1, 10)

capture drop log_income_sq log_liq_sq married_d risk_tol
gen log_income_sq = log_income^2
gen log_liq_sq    = log_liq^2
gen married_d     = (married == 1)
gen risk_tol      = 5 - risk_tolerance

* FM-corrected controls
global controls_part "log_income log_income_sq i.year#c.log_liq i.year#c.log_liq_sq i.age educ_hs educ_somecol educ_college married_d kids kids_sq race_white retired self_employed has_db_pension has_dc_pension i.year"

global controls_full "log_income log_income_sq i.year#c.log_liq i.year#c.log_liq_sq i.age educ_hs educ_somecol educ_college married_d kids kids_sq race_white retired self_employed has_db_pension has_dc_pension pct_liq_in_dc i.year"

di as text _newline "=========================================================="
di as text "    RA-6: AVERAGE MARGINAL EFFECTS (STANDALONE)"
di as text "=========================================================="


/*==============================================================================
    1. BASELINE PARTICIPATION (Table 2, Col 1) — lambda = 1.0
==============================================================================*/

di as text _newline "--- 1. Baseline Participation AME (lambda=1.0) ---"

matrix ame_part = J(5, 1, .)
matrix ame_v_part = J(5, 1, .)

forvalues m = 1/5 {
    quietly probit stock_participation experience_1 ///
        $controls_part if implicate == `m' [pw=wgt], robust
    quietly margins, dydx(experience_1) post
    
    matrix ame_part[`m', 1] = _b[experience_1]
    matrix ame_v_part[`m', 1] = (_se[experience_1])^2
    
    di as text "  Implicate `m': AME = " %7.4f _b[experience_1] ///
        "  se = " %6.4f _se[experience_1]
}

mata {
    b = st_matrix("ame_part"); v = st_matrix("ame_v_part")
    b_bar = mean(b); W = mean(v); B = variance(b)
    V_total = W + (1 + 1/5) * B; se_total = sqrt(V_total)
    st_local("ame_part_final", strofreal(b_bar))
    st_local("ame_se_part_final", strofreal(se_total))
    st_local("ame_t_part_final", strofreal(b_bar / se_total))
}

di as text _newline "  BASELINE PARTICIPATION AME:"
di as text "    dydx = `ame_part_final'  se = `ame_se_part_final'  t = `ame_t_part_final'"
di as text "    Interpretation: 1 unit increase in exp. return -> " ///
    %5.3f = real("`ame_part_final'") " change in P(participation)"
di as text "    Or: 1 pp increase -> " %6.4f = real("`ame_part_final'") * 0.01 " change in P(participation)"
di as text "    p10-p90 spread (~0.044): " %5.3f = real("`ame_part_final'") * 0.044 " pp change"


/*==============================================================================
    2. PRE-2008 PARTICIPATION (Table 3, Col 1) — lambda = 1.2
==============================================================================*/

di as text _newline "--- 2. Pre-2008 Participation AME (lambda=1.2) ---"

matrix ame_pre = J(5, 1, .)
matrix ame_v_pre = J(5, 1, .)

forvalues m = 1/5 {
    quietly probit stock_participation experience_1_2 ///
        $controls_part if implicate == `m' & year <= 2007 [pw=wgt], robust
    quietly margins, dydx(experience_1_2) post
    
    matrix ame_pre[`m', 1] = _b[experience_1_2]
    matrix ame_v_pre[`m', 1] = (_se[experience_1_2])^2
}

mata {
    b = st_matrix("ame_pre"); v = st_matrix("ame_v_pre")
    b_bar = mean(b); W = mean(v); B = variance(b)
    V_total = W + (1 + 1/5) * B; se_total = sqrt(V_total)
    st_local("ame_pre_final", strofreal(b_bar))
    st_local("ame_se_pre_final", strofreal(se_total))
    st_local("ame_t_pre_final", strofreal(b_bar / se_total))
}

di as text "  Pre-2008 AME: dydx = `ame_pre_final'  se = `ame_se_pre_final'  t = `ame_t_pre_final'"


/*==============================================================================
    3. POST-2008 PARTICIPATION (Table 3, Col 2) — lambda = 0.0
==============================================================================*/

di as text _newline "--- 3. Post-2008 Participation AME (lambda=0.0) ---"

matrix ame_post = J(5, 1, .)
matrix ame_v_post = J(5, 1, .)

forvalues m = 1/5 {
    quietly probit stock_participation experience_0 ///
        $controls_part if implicate == `m' & year >= 2010 [pw=wgt], robust
    quietly margins, dydx(experience_0) post
    
    matrix ame_post[`m', 1] = _b[experience_0]
    matrix ame_v_post[`m', 1] = (_se[experience_0])^2
}

mata {
    b = st_matrix("ame_post"); v = st_matrix("ame_v_post")
    b_bar = mean(b); W = mean(v); B = variance(b)
    V_total = W + (1 + 1/5) * B; se_total = sqrt(V_total)
    st_local("ame_post_final", strofreal(b_bar))
    st_local("ame_se_post_final", strofreal(se_total))
    st_local("ame_t_post_final", strofreal(b_bar / se_total))
}

di as text "  Post-2008 AME: dydx = `ame_post_final'  se = `ame_se_post_final'  t = `ame_t_post_final'"


/*==============================================================================
    4. ACCOUNT SPLIT — POOLED (Table 5a) — lambda = 1.0
==============================================================================*/

di as text _newline "--- 4. Account Split AMEs (pooled, lambda=1.0) ---"

* Total participation
matrix ame_total = J(5, 1, .)
matrix ame_v_total = J(5, 1, .)
forvalues m = 1/5 {
    quietly probit stock_participation experience_1 ///
        $controls_part if implicate == `m' [pw=wgt], robust
    quietly margins, dydx(experience_1) post
    matrix ame_total[`m', 1] = _b[experience_1]
    matrix ame_v_total[`m', 1] = (_se[experience_1])^2
}
mata {
    b = st_matrix("ame_total"); v = st_matrix("ame_v_total")
    b_bar = mean(b); W = mean(v); B = variance(b)
    V_total = W + (1 + 1/5) * B; se_total = sqrt(V_total)
    st_local("ame_total_final", strofreal(b_bar))
    st_local("ame_se_total_final", strofreal(se_total))
}
di as text "  Total:      AME = `ame_total_final'  se = `ame_se_total_final'"

* Taxable participation
matrix ame_tax = J(5, 1, .)
matrix ame_v_tax = J(5, 1, .)
forvalues m = 1/5 {
    quietly probit taxable_participation experience_1 ///
        $controls_part if implicate == `m' [pw=wgt], robust
    quietly margins, dydx(experience_1) post
    matrix ame_tax[`m', 1] = _b[experience_1]
    matrix ame_v_tax[`m', 1] = (_se[experience_1])^2
}
mata {
    b = st_matrix("ame_tax"); v = st_matrix("ame_v_tax")
    b_bar = mean(b); W = mean(v); B = variance(b)
    V_total = W + (1 + 1/5) * B; se_total = sqrt(V_total)
    st_local("ame_tax_final", strofreal(b_bar))
    st_local("ame_se_tax_final", strofreal(se_total))
}
di as text "  Taxable:    AME = `ame_tax_final'  se = `ame_se_tax_final'"

* Retirement participation
matrix ame_ret = J(5, 1, .)
matrix ame_v_ret = J(5, 1, .)
forvalues m = 1/5 {
    quietly probit retirement_participation experience_1 ///
        $controls_part if implicate == `m' [pw=wgt], robust
    quietly margins, dydx(experience_1) post
    matrix ame_ret[`m', 1] = _b[experience_1]
    matrix ame_v_ret[`m', 1] = (_se[experience_1])^2
}
mata {
    b = st_matrix("ame_ret"); v = st_matrix("ame_v_ret")
    b_bar = mean(b); W = mean(v); B = variance(b)
    V_total = W + (1 + 1/5) * B; se_total = sqrt(V_total)
    st_local("ame_ret_final", strofreal(b_bar))
    st_local("ame_se_ret_final", strofreal(se_total))
}
di as text "  Retirement: AME = `ame_ret_final'  se = `ame_se_ret_final'"


/*==============================================================================
    5. ACCOUNT SPLIT × PRE/POST (Table 5b) — lambda = 1.0
==============================================================================*/

di as text _newline "--- 5. Account Split × Pre/Post AMEs ---"

* Taxable Pre-2008
matrix ame_tax_pre = J(5, 1, .)
matrix ame_v_tax_pre = J(5, 1, .)
forvalues m = 1/5 {
    quietly probit taxable_participation experience_1 ///
        $controls_part if implicate == `m' & year <= 2007 [pw=wgt], robust
    quietly margins, dydx(experience_1) post
    matrix ame_tax_pre[`m', 1] = _b[experience_1]
    matrix ame_v_tax_pre[`m', 1] = (_se[experience_1])^2
}
mata {
    b = st_matrix("ame_tax_pre"); v = st_matrix("ame_v_tax_pre")
    b_bar = mean(b); W = mean(v); B = variance(b)
    V_total = W + (1 + 1/5) * B; se_total = sqrt(V_total)
    st_local("ame_tax_pre_final", strofreal(b_bar))
    st_local("ame_se_tax_pre_final", strofreal(se_total))
}
di as text "  Tax Pre-2008:  AME = `ame_tax_pre_final'  se = `ame_se_tax_pre_final'"

* Taxable Post-2008
matrix ame_tax_post = J(5, 1, .)
matrix ame_v_tax_post = J(5, 1, .)
forvalues m = 1/5 {
    quietly probit taxable_participation experience_1 ///
        $controls_part if implicate == `m' & year >= 2010 [pw=wgt], robust
    quietly margins, dydx(experience_1) post
    matrix ame_tax_post[`m', 1] = _b[experience_1]
    matrix ame_v_tax_post[`m', 1] = (_se[experience_1])^2
}
mata {
    b = st_matrix("ame_tax_post"); v = st_matrix("ame_v_tax_post")
    b_bar = mean(b); W = mean(v); B = variance(b)
    V_total = W + (1 + 1/5) * B; se_total = sqrt(V_total)
    st_local("ame_tax_post_final", strofreal(b_bar))
    st_local("ame_se_tax_post_final", strofreal(se_total))
}
di as text "  Tax Post-2008: AME = `ame_tax_post_final'  se = `ame_se_tax_post_final'"

* Retirement Pre-2008
matrix ame_ret_pre = J(5, 1, .)
matrix ame_v_ret_pre = J(5, 1, .)
forvalues m = 1/5 {
    quietly probit retirement_participation experience_1 ///
        $controls_part if implicate == `m' & year <= 2007 [pw=wgt], robust
    quietly margins, dydx(experience_1) post
    matrix ame_ret_pre[`m', 1] = _b[experience_1]
    matrix ame_v_ret_pre[`m', 1] = (_se[experience_1])^2
}
mata {
    b = st_matrix("ame_ret_pre"); v = st_matrix("ame_v_ret_pre")
    b_bar = mean(b); W = mean(v); B = variance(b)
    V_total = W + (1 + 1/5) * B; se_total = sqrt(V_total)
    st_local("ame_ret_pre_final", strofreal(b_bar))
    st_local("ame_se_ret_pre_final", strofreal(se_total))
}
di as text "  Ret Pre-2008:  AME = `ame_ret_pre_final'  se = `ame_se_ret_pre_final'"

* Retirement Post-2008
matrix ame_ret_post = J(5, 1, .)
matrix ame_v_ret_post = J(5, 1, .)
forvalues m = 1/5 {
    quietly probit retirement_participation experience_1 ///
        $controls_part if implicate == `m' & year >= 2010 [pw=wgt], robust
    quietly margins, dydx(experience_1) post
    matrix ame_ret_post[`m', 1] = _b[experience_1]
    matrix ame_v_ret_post[`m', 1] = (_se[experience_1])^2
}
mata {
    b = st_matrix("ame_ret_post"); v = st_matrix("ame_v_ret_post")
    b_bar = mean(b); W = mean(v); B = variance(b)
    V_total = W + (1 + 1/5) * B; se_total = sqrt(V_total)
    st_local("ame_ret_post_final", strofreal(b_bar))
    st_local("ame_se_ret_post_final", strofreal(se_total))
}
di as text "  Ret Post-2008: AME = `ame_ret_post_final'  se = `ame_se_ret_post_final'"


/*==============================================================================
    MASTER SUMMARY TABLE
==============================================================================*/

di as text _newline "=========================================================="
di as text "    RA-6: COMPLETE AME SUMMARY (Rubin's Rules)"
di as text "=========================================================="
di as text ""
di as text "  Specification                AME        SE         t"
di as text "  ---------------------------------------------------------------"
di as text "  BASELINE (Table 2)"
di as text "    Participation (lam=1.0)   " %7.3f = real("`ame_part_final'") "    " %7.3f = real("`ame_se_part_final'") "    " %5.2f = real("`ame_t_part_final'")
di as text ""
di as text "  STRUCTURAL BREAK (Table 3)"
di as text "    Pre-2008 (lam=1.2)        " %7.3f = real("`ame_pre_final'") "    " %7.3f = real("`ame_se_pre_final'") "    " %5.2f = real("`ame_t_pre_final'")
di as text "    Post-2008 (lam=0.0)       " %7.3f = real("`ame_post_final'") "    " %7.3f = real("`ame_se_post_final'") "    " %5.2f = real("`ame_t_post_final'")
di as text ""
di as text "  ACCOUNT SPLIT POOLED (Table 5a)"
di as text "    Total                     " %7.3f = real("`ame_total_final'") "    " %7.3f = real("`ame_se_total_final'")
di as text "    Taxable                   " %7.3f = real("`ame_tax_final'") "    " %7.3f = real("`ame_se_tax_final'")
di as text "    Retirement                " %7.3f = real("`ame_ret_final'") "    " %7.3f = real("`ame_se_ret_final'")
di as text ""
di as text "  ACCOUNT SPLIT x PRE/POST (Table 5b)"
di as text "    Tax Pre-2008              " %7.3f = real("`ame_tax_pre_final'") "    " %7.3f = real("`ame_se_tax_pre_final'")
di as text "    Tax Post-2008             " %7.3f = real("`ame_tax_post_final'") "    " %7.3f = real("`ame_se_tax_post_final'")
di as text "    Ret Pre-2008              " %7.3f = real("`ame_ret_pre_final'") "    " %7.3f = real("`ame_se_ret_pre_final'")
di as text "    Ret Post-2008             " %7.3f = real("`ame_ret_post_final'") "    " %7.3f = real("`ame_se_ret_post_final'")
di as text "  ---------------------------------------------------------------"
di as text ""
di as text "  INTERPRETATION NOTE:"
di as text "  AME = change in P(participation) for a 1-unit change in exp. return."
di as text "  Since exp. return is measured as a proportion (e.g., 0.08 = 8%):"
di as text "    - 1 pp increase in exp. return = AME * 0.01"
di as text "    - p10-p90 spread (~0.044) = AME * 0.044"
di as text "=========================================================="

log close
