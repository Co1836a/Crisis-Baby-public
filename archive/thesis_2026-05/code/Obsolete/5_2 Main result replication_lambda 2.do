/* -------------------------------------------------------------------------
   PROJECT: Depression Babies Replication
   FILE:    06_baseline_regression.do
   PURPOSE: Main results table using optimal lambda = 2.0
   ------------------------------------------------------------------------- */

clear all
set more off

global cleaned "C:\Users\chb26\OneDrive\Desktop\EME\Dataset\Cleaned"
global output "C:\Users\chb26\OneDrive\Desktop\EME\Output"

capture mkdir "$output"

use "${cleaned}\scf_final_grid.dta", clear

/* =========================================================================
   STEP 1: PREPARE DATA
   ========================================================================= */

* Keep first implicate only
gen implicate = mod(y1, 10)
keep if implicate == 1
drop implicate

di as text "Observations (first implicate): " _N

* Create control variables
gen age_sq = age^2
gen married_d = (married == 1)
gen has_kids = (kids > 0)
gen retired = (lf != 1)

* Risk tolerance reversed (higher = more risk tolerant)
gen risk_tol_rev = 5 - risk_tolerance
label var risk_tol_rev "Risk Tolerance (1=Low, 4=High)"

* Label key variables for nice table output
label var experience_2 "Experienced Return (λ=2)"
label var log_income "Log Income"
label var log_liq "Log Liquid Assets"
label var age "Age"
label var age_sq "Age Squared"
label var educ_hs "High School"
label var educ_somecol "Some College"
label var educ_college "College+"
label var married_d "Married"
label var has_kids "Has Children"
label var race_white "White"
label var retired "Retired"

/* =========================================================================
   STEP 2: BASELINE REGRESSIONS (Table IV, V, VI Replication)
   ========================================================================= */

di as text _newline "=========================================================="
di as text "       BASELINE RESULTS: OPTIMAL LAMBDA = 2.0"
di as text "=========================================================="

* Define controls
global controls "log_income log_liq age age_sq educ_hs educ_somecol educ_college married_d has_kids race_white retired"

* ----------------------------------------------------------------------
* MODEL 1: STOCK PARTICIPATION (Probit)
* M&N Table IV
* ----------------------------------------------------------------------

di as text _newline "=== Model 1: Stock Market Participation (Probit) ==="

probit stock_participation experience_2 $controls i.year, robust
est store m1_participation

* Calculate marginal effects
margins, dydx(experience_2) atmeans post
est store m1_margins

* Back to probit for storage
probit stock_participation experience_2 $controls i.year, robust
est store m1_participation

di as text "Marginal effect of experience on participation:"
margins, dydx(experience_2) atmeans

* ----------------------------------------------------------------------
* MODEL 2: RISKY SHARE (OLS, Participants Only)
* M&N Table VI
* ----------------------------------------------------------------------

di as text _newline "=== Model 2: Risky Asset Share (OLS, Participants Only) ==="

reg risky_share experience_2 $controls i.year if stock_participation == 1, robust
est store m2_risky_share

* ----------------------------------------------------------------------
* MODEL 3: RISK TOLERANCE (Ordered Probit)
* M&N Table III
* ----------------------------------------------------------------------

di as text _newline "=== Model 3: Risk Tolerance (Ordered Probit) ==="

oprobit risk_tol_rev experience_2 $controls i.year, robust
est store m3_risk_tolerance

/* =========================================================================
   STEP 3: CREATE MAIN RESULTS TABLE
   ========================================================================= */

di as text _newline "=========================================================="
di as text "                    MAIN RESULTS TABLE"
di as text "=========================================================="

esttab m1_participation m2_risky_share m3_risk_tolerance, ///
    cells(b(star fmt(3)) se(par fmt(3))) ///
    star(* 0.10 ** 0.05 *** 0.01) ///
    stats(N r2_p r2, fmt(0 3 3) labels("Observations" "Pseudo R²" "R²")) ///
    keep(experience_2 log_income log_liq age age_sq educ_hs educ_somecol educ_college married_d has_kids race_white retired) ///
    order(experience_2 log_income log_liq age age_sq educ_hs educ_somecol educ_college married_d has_kids race_white retired) ///
    label ///
    title("Table: Effect of Experienced Returns on Financial Risk Taking") ///
    mtitles("Participation (Probit)" "Risky Share (OLS)" "Risk Tolerance (O-Probit)") ///
    addnotes("Standard errors in parentheses, robust to heteroskedasticity" ///
             "Year fixed effects included but not shown" ///
             "Risky Share model estimated on stock market participants only" ///
             "Optimal λ = 2.0 selected via grid search over [0, 5]" ///
             "* p<0.10, ** p<0.05, *** p<0.01")

/* =========================================================================
   STEP 4: SAVE RESULTS
   ========================================================================= */

* Save to CSV
esttab m1_participation m2_risky_share m3_risk_tolerance using "${output}\baseline_results.csv", ///
    cells(b(star fmt(4)) se(par fmt(4))) ///
    star(* 0.10 ** 0.05 *** 0.01) ///
    stats(N r2_p r2, fmt(0 4 4)) ///
    keep(experience_2 log_income log_liq age age_sq educ_hs educ_somecol educ_college married_d has_kids race_white retired) ///
    label replace

* Save to RTF (Word-compatible)
esttab m1_participation m2_risky_share m3_risk_tolerance using "${output}\baseline_results.rtf", ///
    cells(b(star fmt(3)) se(par fmt(3))) ///
    star(* 0.10 ** 0.05 *** 0.01) ///
    stats(N r2_p r2, fmt(0 3 3) labels("Observations" "Pseudo R²" "R²")) ///
    keep(experience_2 log_income log_liq age age_sq educ_hs educ_somecol educ_college married_d has_kids race_white retired) ///
    order(experience_2 log_income log_liq age age_sq educ_hs educ_somecol educ_college married_d has_kids race_white retired) ///
    label replace ///
    title("Table: Effect of Experienced Returns on Financial Risk Taking") ///
    mtitles("Participation (Probit)" "Risky Share (OLS)" "Risk Tolerance (O-Probit)") ///
    addnotes("Standard errors in parentheses" "Year fixed effects included" "*** p<0.01, ** p<0.05, * p<0.10")

/* =========================================================================
   STEP 5: INTERPRETATION SUMMARY
   ========================================================================= */

di as text _newline "=========================================================="
di as text "                    INTERPRETATION"
di as text "=========================================================="
di as text ""
di as text "KEY COEFFICIENT: experience_2 (Experienced Return, λ=2.0)"
di as text ""
di as text "Expected signs (if replicating M&N):"
di as text "  • Participation: POSITIVE (higher exp. returns → more likely to own stocks)"
di as text "  • Risky Share:   POSITIVE (higher exp. returns → higher allocation to stocks)"
di as text "  • Risk Tolerance: POSITIVE (higher exp. returns → more willing to take risk)"
di as text ""
di as text "Your finding: λ = 2.0 (M&N found λ ≈ 1.0-1.5)"
di as text "  → Suggests STRONGER RECENCY BIAS in modern sample (1989-2019)"
di as text "  → Investors today weight recent experiences more heavily"
di as text ""
di as text "=========================================================="
di as text "                    FILES SAVED"
di as text "=========================================================="
di as text "CSV:  ${output}\baseline_results.csv"
di as text "RTF:  ${output}\baseline_results.rtf"
di as text "=========================================================="`