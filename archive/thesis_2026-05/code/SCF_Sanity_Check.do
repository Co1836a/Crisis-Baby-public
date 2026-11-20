/*==============================================================================
    SCF Sanity Checks
    Run on cleaned files before stacking
==============================================================================*/

clear all
set more off

global temp "C:\Users\chb26\OneDrive\Desktop\EME\Dataset\Temp"

/*==============================================================================
    1989
==============================================================================*/
di as text _newline "=============================================="
di as text "           1989 SANITY CHECKS"
di as text "=============================================="

use "${temp}\scf1989_clean.dta", clear

di as text _newline "--- Check 1: Stock Participation Rate ---"
di as text "Expected: ~30-35%"
tab stock_participation [aw=wgt]

di as text _newline "--- Check 2: Risky Share Range ---"
di as text "Expected: Min=0, Max<=1, Mean~0.20-0.30"
summarize risky_share, detail

di as text _newline "--- Check 3: Inflation Adjustment ---"
di as text "Expected: real_income ~ 2x income (1989 dollars → 2019 dollars)"
summarize income real_income
di as text "Ratio (real/nominal): " %4.2f r(mean)
quietly summarize income
local nom = r(mean)
quietly summarize real_income
local real = r(mean)
di as text "Adjustment factor: " %4.2f `real'/`nom'

/*==============================================================================
    2007
==============================================================================*/
di as text _newline "=============================================="
di as text "           2007 SANITY CHECKS"
di as text "=============================================="

use "${temp}\scf2007_clean.dta", clear

di as text _newline "--- Check 1: Stock Participation Rate ---"
di as text "Expected: ~50%"
tab stock_participation [aw=wgt]

di as text _newline "--- Check 2: Risky Share Range ---"
di as text "Expected: Min=0, Max<=1, Mean~0.20-0.30"
summarize risky_share, detail

di as text _newline "--- Check 3: Inflation Adjustment ---"
di as text "Expected: real_income slightly higher than income"
summarize income real_income
quietly summarize income
local nom = r(mean)
quietly summarize real_income
local real = r(mean)
di as text "Adjustment factor: " %4.2f `real'/`nom'

/*==============================================================================
    2019
==============================================================================*/
di as text _newline "=============================================="
di as text "           2019 SANITY CHECKS"
di as text "=============================================="

use "${temp}\scf2019_clean.dta", clear

di as text _newline "--- Check 1: Stock Participation Rate ---"
di as text "Expected: ~50% or slightly lower post-crisis recovery"
tab stock_participation [aw=wgt]

di as text _newline "--- Check 2: Risky Share Range ---"
di as text "Expected: Min=0, Max<=1, Mean~0.20-0.30"
summarize risky_share, detail

di as text _newline "--- Check 3: Inflation Adjustment ---"
di as text "Expected: Ratio = 1 (2019 is base year)"
summarize income real_income
quietly summarize income
local nom = r(mean)
quietly summarize real_income
local real = r(mean)
di as text "Adjustment factor: " %4.2f `real'/`nom'

/*==============================================================================
    Summary
==============================================================================*/
di as text _newline "=============================================="
di as text "           SANITY CHECK COMPLETE"
di as text "=============================================="
di as text "Review the output above for any anomalies."
di as text "Red flags:"
di as text "  - Stock participation < 10% or > 80%"
di as text "  - Risky share max > 1"
di as text "  - 1989 adjustment factor not ~2"
di as text "  - 2019 adjustment factor not = 1"