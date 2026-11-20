/* -------------------------------------------------------------------------
   PROJECT: Depression Babies Replication
   FILE:    03_generate_macro_lags.do
   PURPOSE: Convert Shiller CSV into the Lags file for merging
   ------------------------------------------------------------------------- */

clear all
set more off

global cleaned "C:\Users\chb26\OneDrive\Desktop\EME\Dataset\Cleaned"

* 1. LOAD YOUR CSV
* ----------------------------------------------------------------------
import delimited "${cleaned}\Shiller_cleaned.csv", clear 

* Check what variable names Stata created
describe

* 2. CLEANUP DATES
* ----------------------------------------------------------------------
* Date is "1872.01" format - extract just the year as integer
gen year = floor(date)
drop date
order year

* 3. RENAME VARIABLES
* ----------------------------------------------------------------------
* Stata converts "Real Stock Return" to "realstockreturn"
* pos_ret and neg_ret should import correctly as-is

rename realstockreturn real_stock_return

* Verify the three key variables exist
describe real_stock_return pos_ret neg_ret

* 4. GENERATE LAGS (The Mechanism)
* ----------------------------------------------------------------------
tsset year

display "Generating 90-year history..."
forvalues k = 1/90 {
    * The Return k years ago
    gen R_lag`k' = L`k'.real_stock_return
    
    * The Gain k years ago
    gen R_pos_lag`k' = L`k'.pos_ret
    
    * The Loss k years ago
    gen R_neg_lag`k' = L`k'.neg_ret
}

* 5. SAVE AS NEW FILE
* ----------------------------------------------------------------------
* Keep ONLY the year and the lags
keep year R_lag* R_pos_lag* R_neg_lag*

* Quick check
describe, short
summarize R_lag1 R_lag10 R_lag50 R_lag90

save "${cleaned}\macro_lags.dta", replace

display _newline "SUCCESS! macro_lags.dta created."
display "Location: ${cleaned}\macro_lags.dta"
display "Years covered: " _N
display "Variables: " c(k)