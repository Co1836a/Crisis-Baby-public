/*==============================================================================
    Append All SCF Years (1989-2019) with Sample Restrictions
    Combines 11 survey waves into single dataset
==============================================================================*/

clear all
set more off

global temp "C:\Users\chb26\OneDrive\Desktop\EME\Dataset\Temp"

* Start with 1989
use "${temp}\scf1989_clean.dta", clear

* Append remaining years
append using "${temp}\scf1992_clean.dta"
append using "${temp}\scf1995_clean.dta"
append using "${temp}\scf1998_clean.dta"
append using "${temp}\scf2001_clean.dta"
append using "${temp}\scf2004_clean.dta"
append using "${temp}\scf2007_clean.dta"
append using "${temp}\scf2010_clean.dta"
append using "${temp}\scf2013_clean.dta"
append using "${temp}\scf2016_clean.dta"
append using "${temp}\scf2019_clean.dta"

* Record initial count
local initial_n = _N
di as text _newline "=== INITIAL SAMPLE ==="
di as text "Total observations before restrictions: `initial_n'"

/*==============================================================================
    Sample Restrictions (following M&N)
==============================================================================*/

*------------------------------------------------------------------------------
* Action A: Age Cut (25-75)
*------------------------------------------------------------------------------
local pre_age = _N
drop if age < 25 | age > 75
local post_age = _N
di as text _newline "--- Action A: Age Restriction (25-75) ---"
di as text "Dropped: " `pre_age' - `post_age' " observations"
di as text "Remaining: `post_age'"

*------------------------------------------------------------------------------
* Action B: Negative/Zero Wealth Cut
*------------------------------------------------------------------------------
local pre_liq = _N
drop if real_liq <= 0
local post_liq = _N
di as text _newline "--- Action B: Non-positive Liquid Assets ---"
di as text "Dropped: " `pre_liq' - `post_liq' " observations"
di as text "Remaining: `post_liq'"

*------------------------------------------------------------------------------
* Action C: Outlier Cap (Risky Share capped at 1)
*------------------------------------------------------------------------------
count if risky_share > 1 & risky_share != .
local capped = r(N)
replace risky_share = 1 if risky_share > 1 & risky_share != .
di as text _newline "--- Action C: Risky Share Capped at 1 ---"
di as text "Observations capped: `capped'"

/*==============================================================================
    Summary
==============================================================================*/

di as text _newline "=== FINAL SAMPLE ==="
di as text "Initial observations: `initial_n'"
di as text "Final observations: " _N
di as text "Total dropped: " `initial_n' - _N

di as text _newline "=== Observations by Year ==="
tab year

di as text _newline "=== Stock Participation by Year ==="
tab year stock_participation, row

di as text _newline "=== Risky Share Summary ==="
summarize risky_share, detail

* Save combined dataset
save "${temp}\scf_pooled.dta", replace

di as text _newline "=== POOLED DATASET SAVED ==="
di as text "File: ${temp}\scf_pooled.dta"
di as text "Total observations: " _N
di as text "Total variables: " c(k)