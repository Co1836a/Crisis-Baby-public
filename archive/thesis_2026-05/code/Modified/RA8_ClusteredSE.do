/*==============================================================================
    RA-8 (UPDATED): Clustered Standard Errors at Year × Birth-Cohort Level
    
    Updated for FM-corrected specification:
      - Controls: i.year#c.log_liq, i.age
      - Lambda: participation=1.0, risky_share=0.0, risk_tol=1.5
      - Pre-2008 lambda=1.2, Post-2008 lambda=0.0
      - Output path: \Modified
    
    Requires: scf_final_grid.dta
==============================================================================*/

clear all
set more off

global cleaned "C:\Users\chb26\OneDrive\Desktop\EME\Dataset\Cleaned"
global output  "C:\Users\chb26\OneDrive\Desktop\EME\Output\Modified"

capture mkdir "$output"

log using "${output}\RA_8.log", replace text

/*==============================================================================
    Load Data and Prepare Variables
==============================================================================*/

use "${cleaned}\scf_final_grid.dta", clear

capture drop implicate
gen implicate = mod(y1, 10)

capture drop age_sq log_income_sq log_liq_sq married_d risk_tol
gen age_sq        = age^2
gen log_income_sq = log_income^2
gen log_liq_sq    = log_liq^2
gen married_d     = (married == 1)
gen risk_tol      = 5 - risk_tolerance

/*==============================================================================
    CONSTRUCT CLUSTER VARIABLE
==============================================================================*/

gen birth_year = year - age
gen cohort5    = floor(birth_year / 5) * 5
gen cluster_id = year * 1000 + cohort5

label var birth_year "Birth year (year - age)"
label var cohort5    "5-year birth cohort bin"
label var cluster_id "Cluster: year x 5yr cohort"

quietly tab cluster_id if implicate == 1
di as text "Number of clusters (implicate 1): " r(r)

* FM-corrected controls
global controls_part "log_income log_income_sq i.year#c.log_liq i.year#c.log_liq_sq i.age educ_hs educ_somecol educ_college married_d kids kids_sq race_white retired self_employed has_db_pension has_dc_pension i.year"

global controls_full "log_income log_income_sq i.year#c.log_liq i.year#c.log_liq_sq i.age educ_hs educ_somecol educ_college married_d kids kids_sq race_white retired self_employed has_db_pension has_dc_pension pct_liq_in_dc i.year"

/*==============================================================================
    MODEL 1: Baseline Participation — Robust vs Clustered (lambda=1.0)
==============================================================================*/

di as text _newline "=========================================================="
di as text "    CLUSTERED SE ROBUSTNESS: Stock Participation (lambda=1.0)"
di as text "=========================================================="

matrix b_robust = J(5, 1, .)
matrix v_robust = J(5, 1, .)
matrix b_clust = J(5, 1, .)
matrix v_clust = J(5, 1, .)

forvalues m = 1/5 {
    quietly probit stock_participation experience_1 ///
        $controls_part if implicate == `m' [pw=wgt], vce(robust)
    matrix b_robust[`m', 1] = _b[experience_1]
    matrix v_robust[`m', 1] = (_se[experience_1])^2
    local se_rob_`m' = _se[experience_1]
    
    if `m' == 1 {
        local N_part = e(N)
    }
    
    quietly probit stock_participation experience_1 ///
        $controls_part if implicate == `m' [pw=wgt], vce(cluster cluster_id)
    matrix b_clust[`m', 1] = _b[experience_1]
    matrix v_clust[`m', 1] = (_se[experience_1])^2
    local se_clu_`m' = _se[experience_1]
    
    di as text "  Implicate `m': SE(robust) = " %6.3f `se_rob_`m'' ///
        "  SE(clustered) = " %6.3f `se_clu_`m'' ///
        "  ratio = " %5.2f (`se_clu_`m'' / `se_rob_`m'')
}

mata {
    b = st_matrix("b_robust"); v = st_matrix("v_robust")
    b_bar = mean(b); W = mean(v); B = variance(b)
    V_total = W + (1 + 1/5) * B; se_total = sqrt(V_total)
    st_local("b_rob_final", strofreal(b_bar))
    st_local("se_rob_final", strofreal(se_total))
    st_local("t_rob_final", strofreal(b_bar / se_total))
}

mata {
    b = st_matrix("b_clust"); v = st_matrix("v_clust")
    b_bar = mean(b); W = mean(v); B = variance(b)
    V_total = W + (1 + 1/5) * B; se_total = sqrt(V_total)
    st_local("b_clu_final", strofreal(b_bar))
    st_local("se_clu_final", strofreal(se_total))
    st_local("t_clu_final", strofreal(b_bar / se_total))
}

local se_ratio_part = real("`se_clu_final'") / real("`se_rob_final'")

di as text _newline "  PARTICIPATION (Rubin's Rules):"
di as text "    Robust:    beta = `b_rob_final'  se = `se_rob_final'  t = `t_rob_final'"
di as text "    Clustered: beta = `b_clu_final'  se = `se_clu_final'  t = `t_clu_final'"
di as text "    SE ratio (clustered/robust): " %5.2f `se_ratio_part'

/*==============================================================================
    MODEL 2: Risky Share — Robust vs Clustered (lambda=0.0)
==============================================================================*/

di as text _newline "--- Risky Share (OLS, lambda=0.0) ---"

matrix b_rob_s = J(5, 1, .)
matrix v_rob_s = J(5, 1, .)
matrix b_clu_s = J(5, 1, .)
matrix v_clu_s = J(5, 1, .)

forvalues m = 1/5 {
    quietly reg risky_share experience_0 ///
        $controls_full if implicate == `m' & stock_participation == 1 [pw=wgt], vce(robust)
    matrix b_rob_s[`m', 1] = _b[experience_0]
    matrix v_rob_s[`m', 1] = (_se[experience_0])^2
    
    quietly reg risky_share experience_0 ///
        $controls_full if implicate == `m' & stock_participation == 1 [pw=wgt], vce(cluster cluster_id)
    matrix b_clu_s[`m', 1] = _b[experience_0]
    matrix v_clu_s[`m', 1] = (_se[experience_0])^2
}

mata {
    b = st_matrix("b_rob_s"); v = st_matrix("v_rob_s")
    W = mean(v); B = variance(b); V = W + 1.2*B
    st_local("se_rob_share", strofreal(sqrt(V)))
    
    b = st_matrix("b_clu_s"); v = st_matrix("v_clu_s")
    b_bar = mean(b); W = mean(v); B = variance(b); V = W + 1.2*B
    st_local("b_clu_share", strofreal(b_bar))
    st_local("se_clu_share", strofreal(sqrt(V)))
    st_local("t_clu_share", strofreal(b_bar / sqrt(V)))
}

di as text "    Robust SE:    " `se_rob_share'
di as text "    Clustered SE: " `se_clu_share'
di as text "    Ratio: " %5.2f = real("`se_clu_share'") / real("`se_rob_share'")

/*==============================================================================
    MODEL 3: Risk Tolerance — Robust vs Clustered (lambda=1.5)
==============================================================================*/

di as text _newline "--- Risk Tolerance (Ordered Probit, lambda=1.5) ---"

matrix b_rob_t = J(5, 1, .)
matrix v_rob_t = J(5, 1, .)
matrix b_clu_t = J(5, 1, .)
matrix v_clu_t = J(5, 1, .)

forvalues m = 1/5 {
    quietly oprobit risk_tol experience_1_5 ///
        $controls_full if implicate == `m' [pw=wgt], vce(robust)
    matrix b_rob_t[`m', 1] = _b[experience_1_5]
    matrix v_rob_t[`m', 1] = (_se[experience_1_5])^2
    
    quietly oprobit risk_tol experience_1_5 ///
        $controls_full if implicate == `m' [pw=wgt], vce(cluster cluster_id)
    matrix b_clu_t[`m', 1] = _b[experience_1_5]
    matrix v_clu_t[`m', 1] = (_se[experience_1_5])^2
}

mata {
    b = st_matrix("b_rob_t"); v = st_matrix("v_rob_t")
    W = mean(v); B = variance(b); V = W + 1.2*B
    st_local("se_rob_tol", strofreal(sqrt(V)))
    
    b = st_matrix("b_clu_t"); v = st_matrix("v_clu_t")
    b_bar = mean(b); W = mean(v); B = variance(b); V = W + 1.2*B
    st_local("b_clu_tol", strofreal(b_bar))
    st_local("se_clu_tol", strofreal(sqrt(V)))
    st_local("t_clu_tol", strofreal(b_bar / sqrt(V)))
}

di as text "    Robust SE:    " `se_rob_tol'
di as text "    Clustered SE: " `se_clu_tol'
di as text "    Ratio: " %5.2f = real("`se_clu_tol'") / real("`se_rob_tol'")

/*==============================================================================
    PRE/POST 2008 — Clustered SEs
==============================================================================*/

di as text _newline "=========================================================="
di as text "    CLUSTERED SE: Pre/Post 2008 Participation"
di as text "=========================================================="

* Pre-2008 (lambda = 1.2)
matrix b_pre_r = J(5, 1, .)
matrix v_pre_r = J(5, 1, .)
matrix b_pre_c = J(5, 1, .)
matrix v_pre_c = J(5, 1, .)

forvalues m = 1/5 {
    quietly probit stock_participation experience_1_2 ///
        $controls_part if implicate == `m' & year <= 2007 [pw=wgt], vce(robust)
    matrix b_pre_r[`m', 1] = _b[experience_1_2]
    matrix v_pre_r[`m', 1] = (_se[experience_1_2])^2
    
    quietly probit stock_participation experience_1_2 ///
        $controls_part if implicate == `m' & year <= 2007 [pw=wgt], vce(cluster cluster_id)
    matrix b_pre_c[`m', 1] = _b[experience_1_2]
    matrix v_pre_c[`m', 1] = (_se[experience_1_2])^2
}

mata {
    b = st_matrix("b_pre_r"); v = st_matrix("v_pre_r")
    W = mean(v); B = variance(b); V = W + 1.2*B
    st_local("se_pre_rob", strofreal(sqrt(V)))
    
    b = st_matrix("b_pre_c"); v = st_matrix("v_pre_c")
    b_bar = mean(b); W = mean(v); B = variance(b); V = W + 1.2*B
    st_local("b_pre_clu", strofreal(b_bar))
    st_local("se_pre_clu", strofreal(sqrt(V)))
    st_local("t_pre_clu", strofreal(b_bar / sqrt(V)))
}

di as text "  Pre-2008 (lambda=1.2):"
di as text "    Robust SE:    " `se_pre_rob'
di as text "    Clustered SE: " `se_pre_clu'  "  t = " `t_pre_clu'

* Post-2008 (lambda = 0.0)
matrix b_post_r = J(5, 1, .)
matrix v_post_r = J(5, 1, .)
matrix b_post_c = J(5, 1, .)
matrix v_post_c = J(5, 1, .)

forvalues m = 1/5 {
    quietly probit stock_participation experience_0 ///
        $controls_part if implicate == `m' & year >= 2010 [pw=wgt], vce(robust)
    matrix b_post_r[`m', 1] = _b[experience_0]
    matrix v_post_r[`m', 1] = (_se[experience_0])^2
    
    quietly probit stock_participation experience_0 ///
        $controls_part if implicate == `m' & year >= 2010 [pw=wgt], vce(cluster cluster_id)
    matrix b_post_c[`m', 1] = _b[experience_0]
    matrix v_post_c[`m', 1] = (_se[experience_0])^2
}

mata {
    b = st_matrix("b_post_r"); v = st_matrix("v_post_r")
    W = mean(v); B = variance(b); V = W + 1.2*B
    st_local("se_post_rob", strofreal(sqrt(V)))
    
    b = st_matrix("b_post_c"); v = st_matrix("v_post_c")
    b_bar = mean(b); W = mean(v); B = variance(b); V = W + 1.2*B
    st_local("b_post_clu", strofreal(b_bar))
    st_local("se_post_clu", strofreal(sqrt(V)))
    st_local("t_post_clu", strofreal(b_bar / sqrt(V)))
}

di as text "  Post-2008 (lambda=0.0):"
di as text "    Robust SE:    " `se_post_rob'
di as text "    Clustered SE: " `se_post_clu' "  t = " `t_post_clu'

/*==============================================================================
    SUMMARY
==============================================================================*/

di as text _newline "=========================================================="
di as text "    CLUSTERING ROBUSTNESS SUMMARY"
di as text "=========================================================="
di as text ""
di as text "  Specification            SE(robust)   SE(clustered)   Ratio"
di as text "  ---------------------------------------------------------------"
di as text "  Participation (pooled)   " %7.3f = real("`se_rob_final'") "       " %7.3f = real("`se_clu_final'") "        " %5.2f `se_ratio_part'
di as text "  Risky Share (pooled)     " %7.3f = real("`se_rob_share'") "       " %7.3f = real("`se_clu_share'")  "        " %5.2f = real("`se_clu_share'") / real("`se_rob_share'")
di as text "  Risk Tolerance (pooled)  " %7.3f = real("`se_rob_tol'") "       " %7.3f = real("`se_clu_tol'")  "        " %5.2f = real("`se_clu_tol'") / real("`se_rob_tol'")
di as text "  Part. Pre-2008           " %7.3f = real("`se_pre_rob'") "       " %7.3f = real("`se_pre_clu'")  "        " %5.2f = real("`se_pre_clu'") / real("`se_pre_rob'")
di as text "  Part. Post-2008          " %7.3f = real("`se_post_rob'") "       " %7.3f = real("`se_post_clu'") "        " %5.2f = real("`se_post_clu'") / real("`se_post_rob'")
di as text "  ---------------------------------------------------------------"
di as text ""
di as text "  If ratio ~ 1.0: clustering makes little difference -> footnote"
di as text "  If ratio > 1.5: clustering matters -> report clustered as main"
di as text "=========================================================="

log close