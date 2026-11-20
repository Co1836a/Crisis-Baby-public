/* -------------------------------------------------------------------------
   PROJECT: Depression Babies Replication
   FILE:    07b_structural_break_regression.do
   PURPOSE: Run regressions using period-specific optimal lambda values
   NOTE:    Run 07a_grid_search_by_period.do first to find optimal lambdas
   ------------------------------------------------------------------------- */

clear all
set more off

global cleaned "C:\Users\chb26\OneDrive\Desktop\EME\Dataset\Cleaned"
global output "C:\Users\chb26\OneDrive\Desktop\EME\Output"

/* =========================================================================
   STEP 0: INPUT YOUR OPTIMAL LAMBDAS FROM GRID SEARCH
   
   From 07a grid search results:
   ========================================================================= */

* Pre-2008 optimal lambdas (from grid search)
local lam_pre_part = 1.0
local lam_pre_share = 2.4
local lam_pre_tol = 1.5

* Post-2008 optimal lambdas (from grid search)
local lam_post_part = 0.5
local lam_post_share = 0
local lam_post_tol = 0.3

* Convert to variable names (replace . with _)
local vname_pre_part = subinstr("`lam_pre_part'", ".", "_", .)
local vname_pre_share = subinstr("`lam_pre_share'", ".", "_", .)
local vname_pre_tol = subinstr("`lam_pre_tol'", ".", "_", .)
local vname_post_part = subinstr("`lam_post_part'", ".", "_", .)
local vname_post_share = subinstr("`lam_post_share'", ".", "_", .)
local vname_post_tol = subinstr("`lam_post_tol'", ".", "_", .)

di as text "=========================================================="
di as text "     STRUCTURAL BREAK ANALYSIS WITH PERIOD-SPECIFIC λ"
di as text "=========================================================="
di as text ""
di as text "Pre-2008 lambdas:  Part=`lam_pre_part', Share=`lam_pre_share', Tol=`lam_pre_tol'"
di as text "Post-2008 lambdas: Part=`lam_post_part', Share=`lam_post_share', Tol=`lam_post_tol'"

/* =========================================================================
   STEP 1: LOAD AND PREPARE DATA
   ========================================================================= */

use "${cleaned}\scf_final_grid.dta", clear

* Keep first implicate only
gen implicate = mod(y1, 10)
keep if implicate == 1
drop implicate

* Create control variables
gen age_sq = age^2
gen married_d = (married == 1)
gen has_kids = (kids > 0)
gen retired = (lf != 1)
gen risk_tol_rev = 5 - risk_tolerance

* Define controls
global controls "log_income log_liq age age_sq educ_hs educ_somecol educ_college married_d has_kids race_white retired"

/* =========================================================================
   STEP 2: STOCK PARTICIPATION REGRESSIONS
   ========================================================================= */

di as text _newline "=========================================================="
di as text "          MODEL 1: STOCK PARTICIPATION (Probit)"
di as text "=========================================================="

di as text _newline "--- Pre-2008 (λ = `lam_pre_part') ---"
probit stock_participation experience_`vname_pre_part' $controls i.year if year <= 2007, robust
est store part_pre

di as text _newline "--- Post-2008 (λ = `lam_post_part') ---"
probit stock_participation experience_`vname_post_part' $controls i.year if year >= 2010, robust
est store part_post

/* =========================================================================
   STEP 3: RISKY SHARE REGRESSIONS
   ========================================================================= */

di as text _newline "=========================================================="
di as text "          MODEL 2: RISKY SHARE (OLS, Participants)"
di as text "=========================================================="

di as text _newline "--- Pre-2008 (λ = `lam_pre_share') ---"
reg risky_share experience_`vname_pre_share' $controls i.year if year <= 2007 & stock_participation == 1, robust
est store share_pre

di as text _newline "--- Post-2008 (λ = `lam_post_share') ---"
reg risky_share experience_`vname_post_share' $controls i.year if year >= 2010 & stock_participation == 1, robust
est store share_post

/* =========================================================================
   STEP 4: RISK TOLERANCE REGRESSIONS
   ========================================================================= */

di as text _newline "=========================================================="
di as text "          MODEL 3: RISK TOLERANCE (Ordered Probit)"
di as text "=========================================================="

di as text _newline "--- Pre-2008 (λ = `lam_pre_tol') ---"
oprobit risk_tol_rev experience_`vname_pre_tol' $controls i.year if year <= 2007, robust
est store tol_pre

di as text _newline "--- Post-2008 (λ = `lam_post_tol') ---"
oprobit risk_tol_rev experience_`vname_post_tol' $controls i.year if year >= 2010, robust
est store tol_post

/* =========================================================================
   STEP 5: RESULTS TABLES
   ========================================================================= */

di as text _newline "=========================================================="
di as text "                    RESULTS TABLES"
di as text "=========================================================="

* Table 1: Participation
di as text _newline "--- STOCK PARTICIPATION ---"
esttab part_pre part_post, ///
    cells(b(star fmt(3)) se(par fmt(3))) ///
    star(* 0.10 ** 0.05 *** 0.01) ///
    stats(N r2_p, fmt(0 3) labels("Observations" "Pseudo R²")) ///
    keep(experience_`vname_pre_part' experience_`vname_post_part' log_income log_liq age age_sq) ///
    mtitles("Pre-2008 (λ=`lam_pre_part')" "Post-2008 (λ=`lam_post_part')") ///
    title("Stock Participation: Pre vs Post 2008")

* Table 2: Risky Share
di as text _newline "--- RISKY SHARE ---"
esttab share_pre share_post, ///
    cells(b(star fmt(3)) se(par fmt(3))) ///
    star(* 0.10 ** 0.05 *** 0.01) ///
    stats(N r2, fmt(0 3) labels("Observations" "R²")) ///
    keep(experience_`vname_pre_share' experience_`vname_post_share' log_income log_liq age age_sq) ///
    mtitles("Pre-2008 (λ=`lam_pre_share')" "Post-2008 (λ=`lam_post_share')") ///
    title("Risky Share: Pre vs Post 2008")

* Table 3: Risk Tolerance
di as text _newline "--- RISK TOLERANCE ---"
esttab tol_pre tol_post, ///
    cells(b(star fmt(3)) se(par fmt(3))) ///
    star(* 0.10 ** 0.05 *** 0.01) ///
    stats(N r2_p, fmt(0 3) labels("Observations" "Pseudo R²")) ///
    keep(experience_`vname_pre_tol' experience_`vname_post_tol' log_income log_liq age age_sq) ///
    mtitles("Pre-2008 (λ=`lam_pre_tol')" "Post-2008 (λ=`lam_post_tol')") ///
    title("Risk Tolerance: Pre vs Post 2008")

/* =========================================================================
   STEP 6: SUMMARY TABLE FOR DISSERTATION
   ========================================================================= */

di as text _newline "=========================================================="
di as text "          SUMMARY: STRUCTURAL BREAK FINDINGS"
di as text "=========================================================="
di as text ""
di as text "┌─────────────────────┬──────────────┬──────────────┬──────────┐"
di as text "│ Model               │ Pre-2008     │ Post-2008    │ Change   │"
di as text "├─────────────────────┼──────────────┼──────────────┼──────────┤"
di as text "│ OPTIMAL LAMBDA (λ)  │              │              │          │"

local chg_part = `lam_post_part' - `lam_pre_part'
local chg_share = `lam_post_share' - `lam_pre_share'
local chg_tol = `lam_post_tol' - `lam_pre_tol'

di as text "│   Participation     │     " %3.1f `lam_pre_part' "        │     " %3.1f `lam_post_part' "        │  " %3.1f `chg_part' "     │"
di as text "│   Risky Share       │     " %3.1f `lam_pre_share' "        │     " %3.1f `lam_post_share' "        │  " %3.1f `chg_share' "     │"
di as text "│   Risk Tolerance    │     " %3.1f `lam_pre_tol' "        │     " %3.1f `lam_post_tol' "        │  " %3.1f `chg_tol' "     │"
di as text "└─────────────────────┴──────────────┴──────────────┴──────────┘"
di as text ""
di as text "INTERPRETATION:"
di as text ""
di as text "1. LAMBDA CHANGE (Memory Structure):"
di as text "   • If λ increased → Memory SHORTENED (Information Age hypothesis)"
di as text "   • If λ decreased → Memory LENGTHENED"
di as text "   • M&N (1964-2004) found λ ≈ 1.0-1.5"
di as text ""
di as text "2. BETA CHANGE (Effect Magnitude):"
di as text "   • Compare coefficients in tables above"
di as text "   • If β decreased → Experience matters LESS (TINA hypothesis)"
di as text "   • If β increased → Experience matters MORE (Scarring hypothesis)"
di as text ""

/* =========================================================================
   STEP 7: SAVE RESULTS
   ========================================================================= */

* Save all results to CSV
esttab part_pre part_post using "${output}\structural_break_participation.csv", ///
    cells(b(star fmt(4)) se(par fmt(4))) replace

esttab share_pre share_post using "${output}\structural_break_risky_share.csv", ///
    cells(b(star fmt(4)) se(par fmt(4))) replace

esttab tol_pre tol_post using "${output}\structural_break_risk_tolerance.csv", ///
    cells(b(star fmt(4)) se(par fmt(4))) replace

* Combined RTF for dissertation
esttab part_pre part_post share_pre share_post tol_pre tol_post ///
    using "${output}\structural_break_all.rtf", ///
    cells(b(star fmt(3)) se(par fmt(3))) ///
    star(* 0.10 ** 0.05 *** 0.01) ///
    mtitles("Part Pre" "Part Post" "Share Pre" "Share Post" "Tol Pre" "Tol Post") ///
    title("Structural Break Analysis: Pre vs Post 2008") ///
    addnotes("Period-specific optimal λ used for each regression" ///
             "Pre-2008: 1989-2007; Post-2008: 2010-2019" ///
             "Standard errors in parentheses") ///
    replace

di as text _newline "=========================================================="
di as text "                    FILES SAVED"
di as text "=========================================================="
di as text "CSV files:  ${output}\structural_break_*.csv"
di as text "RTF file:   ${output}\structural_break_all.rtf"
di as text "=========================================================="