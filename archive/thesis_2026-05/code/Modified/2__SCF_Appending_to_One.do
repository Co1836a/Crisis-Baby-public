/*==============================================================================
    Append All SCF Years (1989-2019) with Sample Restrictions
    Combines 11 survey waves into single dataset
    
    Updated: Added outlier caps for taxable and retirement risky shares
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
* Action B: Negative/Zero Liquid Wealth Cut
*------------------------------------------------------------------------------
local pre_liq = _N
drop if real_liq <= 0
local post_liq = _N
di as text _newline "--- Action B: Non-positive Liquid Assets ---"
di as text "Dropped: " `pre_liq' - `post_liq' " observations"
di as text "Remaining: `post_liq'"

*------------------------------------------------------------------------------
* Action C: Outlier Cap (all risky share variants capped at 1)
*------------------------------------------------------------------------------
foreach var in risky_share taxable_risky_share retirement_risky_share {
    count if `var' > 1 & `var' != .
    local capped = r(N)
    replace `var' = 1 if `var' > 1 & `var' != .
    di as text "--- `var' capped at 1: `capped' observations ---"
}

/*==============================================================================
    Summary
==============================================================================*/

di as text _newline "=== FINAL SAMPLE ==="
di as text "Initial observations: `initial_n'"
di as text "Final observations: " _N
di as text "Total dropped: " `initial_n' - _N

di as text _newline "=== Observations by Year ==="
tab year

di as text _newline "=== Total Stock Participation by Year ==="
tab year stock_participation, row

di as text _newline "=== Taxable Stock Participation by Year ==="
tab year taxable_participation, row

di as text _newline "=== Retirement Stock Participation by Year ==="
tab year retirement_participation, row

di as text _newline "=== Risky Share Summary (Total) ==="
summarize risky_share, detail

di as text _newline "=== Risky Share Summary (Taxable) ==="
summarize taxable_risky_share, detail

* Save combined dataset
save "${temp}\scf_pooled.dta", replace

di as text _newline "=== POOLED DATASET SAVED ==="
di as text "File: ${temp}\scf_pooled.dta"
di as text "Total observations: " _N
di as text "Total variables: " c(k)
