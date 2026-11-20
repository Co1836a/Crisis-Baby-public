/*==============================================================================
    RA-11 (UPDATED): Internet Use Proxy for the Information Age Hypothesis
    
    Updated: 
      - Output path -> \Output\Modified
      - iinternet confirmed to exist in dataset from 1998 onward
      - Removed variable-name guessing logic
    
    Uses: lambda = 1.0 (pooled), 1.2 (pre-2008), 0.0 (post-2008)
    Requires: scf_final_grid.dta with iinternet variable
==============================================================================*/

clear all
set more off

global cleaned "C:\Users\chb26\OneDrive\Desktop\EME\Dataset\Cleaned"
global output  "C:\Users\chb26\OneDrive\Desktop\EME\Output\Modified"
capture mkdir "$output"

log using "${output}\RA_11.log", replace text

use "${cleaned}\scf_final_grid.dta", clear
capture drop implicate
gen implicate = mod(y1, 10)
capture drop log_income_sq log_liq_sq married_d
gen log_income_sq = log_income^2
gen log_liq_sq    = log_liq^2
gen married_d     = (married == 1)

* FM-corrected controls
global controls_part "log_income log_income_sq i.year#c.log_liq i.year#c.log_liq_sq i.age educ_hs educ_somecol educ_college married_d kids kids_sq race_white retired self_employed has_db_pension has_dc_pension i.year"

/*==============================================================================
    STEP 1: INSPECT INTERNET VARIABLE
==============================================================================*/

di as text _newline "=========================================================="
di as text "    RA-11: INTERNET VARIABLE DIAGNOSTICS"
di as text "=========================================================="

confirm variable iinternet
di as text "  iinternet confirmed."

* Distribution by year (weighted)
di as text _newline "--- Weighted internet use rate by year (implicate 1) ---"
forvalues y = 1989(3)2019 {
    quietly count if implicate == 1 & year == `y' & iinternet != .
    if r(N) > 0 {
        quietly summarize iinternet if implicate == 1 & year == `y' [aw=wgt]
        di as text "  `y': " %5.1f = r(mean)*100 "% use internet for investing (N=" r(N) ")"
    }
    else {
        di as text "  `y': not available"
    }
}

* Sample size
count if implicate == 1 & iinternet != .
di as text _newline "  Observations with internet data (imp 1): " r(N)
count if implicate == 1
di as text "  Total observations (imp 1): " r(N)

/*==============================================================================
    STEP 2: CREATE INTERACTION VARIABLE
==============================================================================*/

gen exp_x_internet = experience_1 * iinternet
label var exp_x_internet "Experienced Return (lam=1.0) × Internet Use"

/*==============================================================================
    STEP 3: BASELINE ON RESTRICTED SAMPLE (years with iinternet only)
==============================================================================*/

di as text _newline "=========================================================="
di as text "    BASELINE ON RESTRICTED SAMPLE"
di as text "=========================================================="

matrix b_base = J(5, 1, .)
matrix v_base = J(5, 1, .)

forvalues m = 1/5 {
    quietly probit stock_participation experience_1 ///
        $controls_part if implicate == `m' & iinternet != . [pw=wgt], robust
    matrix b_base[`m', 1] = _b[experience_1]
    matrix v_base[`m', 1] = (_se[experience_1])^2
    if `m' == 1 {
        est store baseline_1998
        local N_base = e(N)
    }
}

mata {
    b = st_matrix("b_base"); v = st_matrix("v_base")
    b_bar = mean(b); W = mean(v); B = variance(b)
    V_total = W + (1 + 1/5) * B; se_total = sqrt(V_total)
    st_local("b_base_final", strofreal(b_bar))
    st_local("se_base_final", strofreal(se_total))
    st_local("t_base_final", strofreal(b_bar / se_total))
}
di as text "  Baseline (restricted sample): beta = `b_base_final'  se = `se_base_final'  t = `t_base_final'"

/*==============================================================================
    STEP 4: WITH INTERNET DUMMY (no interaction)
==============================================================================*/

di as text _newline "--- With internet dummy (no interaction) ---"

matrix b_inet = J(5, 1, .)
matrix v_inet = J(5, 1, .)
matrix b_inet_d = J(5, 1, .)
matrix v_inet_d = J(5, 1, .)

forvalues m = 1/5 {
    quietly probit stock_participation experience_1 iinternet ///
        $controls_part if implicate == `m' & iinternet != . [pw=wgt], robust
    matrix b_inet[`m', 1] = _b[experience_1]
    matrix v_inet[`m', 1] = (_se[experience_1])^2
    matrix b_inet_d[`m', 1] = _b[iinternet]
    matrix v_inet_d[`m', 1] = (_se[iinternet])^2
    if `m' == 1 {
        est store with_internet
    }
}

mata {
    b = st_matrix("b_inet"); v = st_matrix("v_inet")
    b_bar = mean(b); W = mean(v); B = variance(b)
    V_total = W + (1 + 1/5) * B; se_total = sqrt(V_total)
    st_local("b_inet_final", strofreal(b_bar))
    st_local("se_inet_final", strofreal(se_total))

    b = st_matrix("b_inet_d"); v = st_matrix("v_inet_d")
    b_bar = mean(b); W = mean(v); B = variance(b)
    V_total = W + (1 + 1/5) * B; se_total = sqrt(V_total)
    st_local("b_inet_d_final", strofreal(b_bar))
    st_local("se_inet_d_final", strofreal(se_total))
    st_local("t_inet_d_final", strofreal(b_bar / se_total))
}
di as text "  Exp. Return: beta = `b_inet_final'  se = `se_inet_final'"
di as text "  Internet:    beta = `b_inet_d_final'  se = `se_inet_d_final'  t = `t_inet_d_final'"

/*==============================================================================
    STEP 5: INTERACTION MODEL (the key test)
    
    b3 < 0 => internet users have WEAKER experience effect
              (Information Age hypothesis supported)
==============================================================================*/

di as text _newline "=========================================================="
di as text "    INTERACTION MODEL: ExpReturn × Internet Use"
di as text "=========================================================="

matrix b_exp      = J(5, 1, .)
matrix v_exp      = J(5, 1, .)
matrix b_int_d    = J(5, 1, .)
matrix v_int_d    = J(5, 1, .)
matrix b_interact = J(5, 1, .)
matrix v_interact = J(5, 1, .)

forvalues m = 1/5 {
    quietly probit stock_participation experience_1 iinternet exp_x_internet ///
        $controls_part if implicate == `m' & iinternet != . [pw=wgt], robust
    
    matrix b_exp[`m', 1]      = _b[experience_1]
    matrix v_exp[`m', 1]      = (_se[experience_1])^2
    matrix b_int_d[`m', 1]    = _b[iinternet]
    matrix v_int_d[`m', 1]    = (_se[iinternet])^2
    matrix b_interact[`m', 1] = _b[exp_x_internet]
    matrix v_interact[`m', 1] = (_se[exp_x_internet])^2
    
    if `m' == 1 {
        est store interaction_model
        local N_interact = e(N)
    }
    
    di as text "  Implicate `m': b_exp = " %7.3f _b[experience_1] ///
        "  b_internet = " %7.3f _b[iinternet] ///
        "  b_interact = " %7.3f _b[exp_x_internet]
}

mata {
    b = st_matrix("b_exp"); v = st_matrix("v_exp")
    b_bar = mean(b); W = mean(v); B = variance(b)
    V_total = W + (1 + 1/5) * B; se_total = sqrt(V_total)
    st_local("b_exp_final", strofreal(b_bar))
    st_local("se_exp_final", strofreal(se_total))
    st_local("t_exp_final", strofreal(b_bar / se_total))
}
mata {
    b = st_matrix("b_int_d"); v = st_matrix("v_int_d")
    b_bar = mean(b); W = mean(v); B = variance(b)
    V_total = W + (1 + 1/5) * B; se_total = sqrt(V_total)
    st_local("b_intd_final", strofreal(b_bar))
    st_local("se_intd_final", strofreal(se_total))
    st_local("t_intd_final", strofreal(b_bar / se_total))
}
mata {
    b = st_matrix("b_interact"); v = st_matrix("v_interact")
    b_bar = mean(b); W = mean(v); B = variance(b)
    V_total = W + (1 + 1/5) * B; se_total = sqrt(V_total)
    st_local("b_inter_final", strofreal(b_bar))
    st_local("se_inter_final", strofreal(se_total))
    st_local("t_inter_final", strofreal(b_bar / se_total))
}

di as text _newline "  RUBIN'S RULES (Interaction Model):"
di as text "    Experienced Return (non-users): beta = `b_exp_final'  se = `se_exp_final'  t = `t_exp_final'"
di as text "    Internet Use:                   beta = `b_intd_final'  se = `se_intd_final'  t = `t_intd_final'"
di as text "    ExpReturn × Internet:           beta = `b_inter_final'  se = `se_inter_final'  t = `t_inter_final'"
di as text ""
di as text "    For NON-internet users: experience effect = `b_exp_final'"
di as text "    For INTERNET users:     experience effect = " %7.3f = real("`b_exp_final'") + real("`b_inter_final'")

if real("`b_inter_final'") < 0 {
    di as text "    -> Interaction NEGATIVE: consistent with Information Age hypothesis."
}
else {
    di as text "    -> Interaction POSITIVE/ZERO: not consistent with Information Age hypothesis."
}

/*==============================================================================
    STEP 6: PRE/POST 2008 INTERACTION
==============================================================================*/

di as text _newline "=========================================================="
di as text "    PRE/POST 2008: INTERACTION MODEL"
di as text "=========================================================="

* Internet use rates pre/post
quietly summarize iinternet if implicate == 1 & year <= 2007 & iinternet != . [aw=wgt]
di as text "  Pre-2008 internet use:  " %5.1f = r(mean)*100 "%"
quietly summarize iinternet if implicate == 1 & year >= 2010 & iinternet != . [aw=wgt]
di as text "  Post-2008 internet use: " %5.1f = r(mean)*100 "%"

* Pre-2008 (lambda=1.2)
capture drop exp12_x_internet
gen exp12_x_internet = experience_1_2 * iinternet

di as text _newline "--- Pre-2008 Interaction (lambda=1.2) ---"
matrix b_pre_inter = J(5, 1, .)
matrix v_pre_inter = J(5, 1, .)

forvalues m = 1/5 {
    quietly probit stock_participation experience_1_2 iinternet exp12_x_internet ///
        $controls_part if implicate == `m' & year <= 2007 & iinternet != . [pw=wgt], robust
    matrix b_pre_inter[`m', 1] = _b[exp12_x_internet]
    matrix v_pre_inter[`m', 1] = (_se[exp12_x_internet])^2
    if `m' == 1 {
        est store pre_interact
    }
}

mata {
    b = st_matrix("b_pre_inter"); v = st_matrix("v_pre_inter")
    b_bar = mean(b); W = mean(v); B = variance(b)
    V_total = W + (1 + 1/5) * B; se_total = sqrt(V_total)
    st_local("b_pre_int", strofreal(b_bar))
    st_local("se_pre_int", strofreal(se_total))
    st_local("t_pre_int", strofreal(b_bar / se_total))
}
di as text "  Pre-2008 interaction: beta = `b_pre_int'  se = `se_pre_int'  t = `t_pre_int'"

* Post-2008 (lambda=0.0)
capture drop exp0_x_internet
gen exp0_x_internet = experience_0 * iinternet

di as text _newline "--- Post-2008 Interaction (lambda=0.0) ---"
matrix b_post_inter = J(5, 1, .)
matrix v_post_inter = J(5, 1, .)

forvalues m = 1/5 {
    quietly probit stock_participation experience_0 iinternet exp0_x_internet ///
        $controls_part if implicate == `m' & year >= 2010 & iinternet != . [pw=wgt], robust
    matrix b_post_inter[`m', 1] = _b[exp0_x_internet]
    matrix v_post_inter[`m', 1] = (_se[exp0_x_internet])^2
    if `m' == 1 {
        est store post_interact
    }
}

mata {
    b = st_matrix("b_post_inter"); v = st_matrix("v_post_inter")
    b_bar = mean(b); W = mean(v); B = variance(b)
    V_total = W + (1 + 1/5) * B; se_total = sqrt(V_total)
    st_local("b_post_int", strofreal(b_bar))
    st_local("se_post_int", strofreal(se_total))
    st_local("t_post_int", strofreal(b_bar / se_total))
}
di as text "  Post-2008 interaction: beta = `b_post_int'  se = `se_post_int'  t = `t_post_int'"

/*==============================================================================
    SUMMARY
==============================================================================*/

di as text _newline "=========================================================="
di as text "    RA-11 SUMMARY: INFORMATION AGE HYPOTHESIS"
di as text "=========================================================="
di as text ""
di as text "  POOLED:"
di as text "    Baseline beta (no internet):      `b_base_final'  (t=`t_base_final')"
di as text "    Exp. Return (non-users):          `b_exp_final'  (t=`t_exp_final')"
di as text "    Internet dummy:                   `b_intd_final'  (t=`t_intd_final')"
di as text "    ExpReturn × Internet:             `b_inter_final'  (t=`t_inter_final')"
di as text ""
di as text "  PRE/POST 2008:"
di as text "    Pre-2008 interaction:             `b_pre_int'  (t=`t_pre_int')"
di as text "    Post-2008 interaction:            `b_post_int'  (t=`t_post_int')"
di as text "=========================================================="

esttab baseline_1998 with_internet interaction_model ///
    using "${output}\ra11_internet_interaction.rtf", ///
    cells(b(star fmt(3)) se(par fmt(3))) ///
    star(* 0.10 ** 0.05 *** 0.01) ///
    stats(N r2_p, fmt(0 3) labels("Observations" "Pseudo R²")) ///
    drop(*.year* *.age*) ///
    label replace ///
    title("RA-11: Internet Use and the Experience Effect") ///
    mtitles("Baseline" "+Internet" "+Interaction") ///
    addnotes("Sample restricted to waves with internet variable available." ///
             "Robust SE. Year FE and age dummies included." ///
             "*** p<0.01, ** p<0.05, * p<0.10")
			 
			 
			 
log close 
