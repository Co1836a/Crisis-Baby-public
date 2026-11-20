/*==============================================================================
    BLOCK B - PART 2: Main Results Table
    
    Uses optimal lambdas from grid search (Part 1):
      Participation:  lambda = 0.6  -> variable: experience__6
      Risky Share:    lambda = 0.0  -> variable: experience_0
      Risk Tolerance: lambda = 1.3  -> variable: experience_1_3
    
    All 5 implicates with Rubin's Rules and SCF weights.
    
    Requires: scf_final_grid.dta (from 3.2)
==============================================================================*/

clear all
set more off



global cleaned "C:\Users\chb26\OneDrive\Desktop\EME\Dataset\Cleaned"
global output  "C:\Users\chb26\OneDrive\Desktop\EME\Output\Modified"

capture mkdir "$output"

capture log close
log using "${output}\block_b2.log", replace text

/*==============================================================================
    HARDCODED OPTIMAL LAMBDAS (from Block B Part 1 grid search)
    
    Update these if you re-run the grid search with different controls/data.
==============================================================================*/

* Lambda values (for display)
local lam_part = 1.0
local lam_share = 0
local lam_tol = 1.5

* Corresponding variable names in the dataset
* Lambda 0.6 -> Stata stores as ".6" -> subinstr gives "_6" -> variable is experience__6
* Lambda 0.0 -> variable is experience_0
* Lambda 1.3 -> variable is experience_1_5
local var_part  "experience_1"
local var_share "experience_0"
local var_tol   "experience_1_5"

di as text "=========================================================="
di as text "    MAIN RESULTS: RUBIN'S RULES (5 Implicates)"
di as text "=========================================================="
di as text ""
di as text "  Participation:  lambda = `lam_part'   var = `var_part'"
di as text "  Risky Share:    lambda = `lam_share'  var = `var_share'"
di as text "  Risk Tolerance: lambda = `lam_tol'    var = `var_tol'"

/*==============================================================================
    Load Data and Prepare Variables
==============================================================================*/

use "${cleaned}\scf_final_grid.dta", clear

* --- DIAGNOSTIC: check what's loaded ---
count
ds risk*
* --- END DIAGNOSTIC ---

* Implicate identifier
gen implicate = mod(y1, 10)
tab implicate

* Derived variables
capture drop age_sq
capture drop log_income_sq
capture drop log_liq_sq
capture drop married_d
gen age_sq       = age^2
gen log_income_sq = log_income^2
gen log_liq_sq   = log_liq^2
gen married_d    = (married == 1)
gen risktol      = 5 - risk_tolerance
label var risktol "Risk Tolerance (1=Low, 4=High)"

* Verify experience variables exist
confirm variable `var_part'
confirm variable `var_share'
confirm variable `var_tol'
di as text "All experience variables confirmed."

* Controls for participation (exclude pct_liq_in_dc — mechanically linked to outcome)
global controls_part "log_income log_income_sq i.year#c.log_liq i.year#c.log_liq_sq i.age educ_hs educ_somecol educ_college married_d kids kids_sq race_white retired self_employed has_db_pension has_dc_pension i.year"

* Controls for risky share and risk tolerance (full set)
global controls_full "log_income log_income_sq i.year#c.log_liq i.year#c.log_liq_sq i.age educ_hs educ_somecol educ_college married_d kids kids_sq race_white retired self_employed has_db_pension has_dc_pension pct_liq_in_dc i.year"

/*==============================================================================
    Model 1: Stock Participation (Probit) - Rubin's Rules
==============================================================================*/

di as text _newline "--- Model 1: Stock Participation (Probit, lambda=`lam_part') ---"

matrix b_part = J(5, 1, .)
matrix v_part = J(5, 1, .)

forvalues m = 1/5 {
    quietly probit stock_participation `var_part' ///
        $controls_part if implicate == `m' [pw=wgt], robust
    
    matrix b_part[`m', 1] = _b[`var_part']
    matrix v_part[`m', 1] = (_se[`var_part'])^2
    
    if `m' == 1 {
        est store part_imp1
        local N_part = e(N)
    }
    
    di as text "  Implicate `m': beta = " %7.3f _b[`var_part'] ///
        "  se = " %6.3f _se[`var_part']
}

mata {
    b = st_matrix("b_part")
    v = st_matrix("v_part")
    b_bar = mean(b)
    W = mean(v)
    B = variance(b)
    V_total = W + (1 + 1/5) * B
    se_total = sqrt(V_total)
    st_local("b_part_final", strofreal(b_bar))
    st_local("se_part_final", strofreal(se_total))
    st_local("t_part_final", strofreal(b_bar / se_total))
}

di as text _newline "  RUBIN'S RULES: beta = `b_part_final'  se = `se_part_final'  t = `t_part_final'"




/*==============================================================================
    Model 2: Risky Share (OLS, Participants Only) - Rubin's Rules
==============================================================================*/

di as text _newline "--- Model 2: Risky Share (OLS, lambda=`lam_share') ---"

matrix b_share = J(5, 1, .)
matrix v_share = J(5, 1, .)

forvalues m = 1/5 {
    quietly reg risky_share `var_share' ///
        $controls_full if implicate == `m' & stock_participation == 1 [pw=wgt], robust
    
    matrix b_share[`m', 1] = _b[`var_share']
    matrix v_share[`m', 1] = (_se[`var_share'])^2
    
    if `m' == 1 {
        est store share_imp1
        local N_share = e(N)
    }
    
    di as text "  Implicate `m': beta = " %7.3f _b[`var_share'] ///
        "  se = " %6.3f _se[`var_share']
}

mata {
    b = st_matrix("b_share")
    v = st_matrix("v_share")
    b_bar = mean(b)
    W = mean(v)
    B = variance(b)
    V_total = W + (1 + 1/5) * B
    se_total = sqrt(V_total)
    st_local("b_share_final", strofreal(b_bar))
    st_local("se_share_final", strofreal(se_total))
    st_local("t_share_final", strofreal(b_bar / se_total))
}

di as text _newline "  RUBIN'S RULES: beta = `b_share_final'  se = `se_share_final'  t = `t_share_final'"

/*==============================================================================
    Model 3: Risk Tolerance (Ordered Probit) - Rubin's Rules
==============================================================================*/

di as text _newline "--- Model 3: Risk Tolerance (Ordered Probit, lambda=`lam_tol') ---"

matrix b_tol = J(5, 1, .)
matrix v_tol = J(5, 1, .)

forvalues m = 1/5 {
    quietly oprobit risk_tol `var_tol' ///
        $controls_full if implicate == `m' [pw=wgt], robust
    
    matrix b_tol[`m', 1] = _b[`var_tol']
    matrix v_tol[`m', 1] = (_se[`var_tol'])^2
    
    if `m' == 1 {
        est store tol_imp1
        local N_tol = e(N)
    }
    
    di as text "  Implicate `m': beta = " %7.3f _b[`var_tol'] ///
        "  se = " %6.3f _se[`var_tol']
}

mata {
    b = st_matrix("b_tol")
    v = st_matrix("v_tol")
    b_bar = mean(b)
    W = mean(v)
    B = variance(b)
    V_total = W + (1 + 1/5) * B
    se_total = sqrt(V_total)
    st_local("b_tol_final", strofreal(b_bar))
    st_local("se_tol_final", strofreal(se_total))
    st_local("t_tol_final", strofreal(b_bar / se_total))
}

di as text _newline "  RUBIN'S RULES: beta = `b_tol_final'  se = `se_tol_final'  t = `t_tol_final'"




/*==============================================================================
    MAIN RESULTS SUMMARY TABLE
==============================================================================*/

di as text _newline "=========================================================="
di as text "    TABLE 2: EFFECT OF EXPERIENCED RETURNS ON RISK TAKING"
di as text "    (Rubin's Rules, All 5 Implicates, SCF Weights)"
di as text "=========================================================="
di as text ""
di as text "                          (1)            (2)            (3)"
di as text "                      Participation   Risky Share   Risk Tolerance"
di as text "                        (Probit)        (OLS)       (Ord. Probit)"
di as text "-------------------------------------------------------------------"
di as text "Experienced Return    " %8.3f = real("`b_part_final'") "        " %8.3f = real("`b_share_final'") "        " %8.3f = real("`b_tol_final'")
di as text "                      (" %6.3f = real("`se_part_final'") ")      (" %6.3f = real("`se_share_final'") ")      (" %6.3f = real("`se_tol_final'") ")"
di as text ""
di as text "Optimal Lambda         " %4.1f `lam_part' "           " %4.1f `lam_share' "           " %4.1f `lam_tol'
di as text "N (per implicate)      " %6.0f `N_part' "         " %6.0f `N_share' "         " %6.0f `N_tol'
di as text "-------------------------------------------------------------------"
di as text "Controls: log income (+ sq), log liq assets (+ sq, x year),"
di as text "  age, age sq, education, race, married, kids (+ sq),"
di as text "  retired, self-employed, DB pension, DC pension, % liq in DC"
di as text "Year fixed effects: Yes"
di as text "Standard errors: Rubin's Rules (5 implicates), robust"
di as text "Risky Share: conditional on stock market participation"
di as text "-------------------------------------------------------------------"

/*==============================================================================
    EXPORT IMPLICATE 1 FULL TABLE (reference)
==============================================================================*/

esttab part_imp1 share_imp1 tol_imp1, ///
    cells(b(star fmt(3)) se(par fmt(3))) ///
    star(* 0.10 ** 0.05 *** 0.01) ///
    stats(N r2_p r2, fmt(0 3 3) labels("Observations" "Pseudo R²" "R²")) ///
    drop(*.year* *.age*) ///
    label ///
    title("Table 2: Coefficients (Implicate 1, for reference)") ///
    mtitles("Participation" "Risky Share" "Risk Tolerance") ///
    addnotes("Robust SE. Year FE included but not shown." ///
             "Final paper reports Rubin's Rules estimates." ///
             "*** p<0.01, ** p<0.05, * p<0.10")

esttab part_imp1 share_imp1 tol_imp1 using "${output}\table2_baseline_results.rtf", ///
    cells(b(star fmt(3)) se(par fmt(3))) ///
    star(* 0.10 ** 0.05 *** 0.01) ///
    stats(N r2_p r2, fmt(0 3 3) labels("Observations" "Pseudo R²" "R²")) ///
    drop(*.year* *.age*) ///
    label replace ///
    title("Table 2: Effect of Experienced Returns on Financial Risk Taking") ///
    mtitles("Participation (Probit)" "Risky Share (OLS)" "Risk Tolerance (O-Probit)") ///
    addnotes("Robust SE. Year FE included." ///
             "Rubin's Rules estimates (5 implicates) reported in text." ///
             "*** p<0.01, ** p<0.05, * p<0.10")

/*==============================================================================
    SUMMARY
==============================================================================*/

di as text _newline "=========================================================="
di as text "    BLOCK B PART 2 COMPLETE"
di as text "=========================================================="
di as text ""
di as text "Main results:  ${output}\table2_baseline_results.rtf"
di as text ""
di as text "OPTIMAL LAMBDAS:"
di as text "  Participation:  `lam_part'"
di as text "  Risky Share:    `lam_share'"
di as text "  Risk Tolerance: `lam_tol'"
di as text ""
di as text "NEXT: Run Block C (Structural Break Analysis)"
di as text "=========================================================="


log close
