/*==============================================================================
    Merge SCF Pooled Data with Macro Lags
    (Merge only - no experience calculations)
==============================================================================*/

clear all
set more off

global temp "C:\Users\chb26\OneDrive\Desktop\EME\Dataset\Temp"
global cleaned "C:\Users\chb26\OneDrive\Desktop\EME\Dataset\Cleaned"

* Load SCF pooled data
use "${temp}\scf_pooled.dta", clear

di as text "SCF observations before merge: " _N

* Merge with macro lags
merge m:1 year using "${cleaned}\macro_lags.dta"

* Check merge results
tab _merge

* Keep only matched observations
keep if _merge == 3
drop _merge

di as text _newline "SCF observations after merge: " _N

* Quick verification - check that lag variables are attached
summarize R_lag1 R_lag10 R_lag50

* Save merged dataset
save "${temp}\scf_with_lags.dta", replace

di as text _newline "=== MERGE COMPLETE ==="
di as text "File saved: ${temp}\scf_with_lags.dta"
di as text "Observations: " _N
di as text "Variables: " c(k)