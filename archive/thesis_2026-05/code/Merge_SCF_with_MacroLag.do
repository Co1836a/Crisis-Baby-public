/* -------------------------------------------------------------------------
   PROJECT: Depression Babies Replication
   FILE:    04_merge_micro_macro.do
   PURPOSE: Merge SCF pooled data with macro lags and calculate experience
   ------------------------------------------------------------------------- */

clear all
set more off

global temp "C:\Users\chb26\OneDrive\Desktop\EME\Dataset\Temp"
global cleaned "C:\Users\chb26\OneDrive\Desktop\EME\Dataset\Cleaned"

/*==============================================================================
    Step 1: Load SCF Pooled Data
==============================================================================*/

use "${temp}\scf_pooled.dta", clear

di as text "SCF observations: " _N
tab year

/*==============================================================================
    Step 2: Merge with Macro Lags
==============================================================================*/

* Merge macro lags (many SCF obs per year, one macro row per year)
merge m:1 year using "${cleaned}\macro_lags.dta"

* Check merge results
tab _merge

* _merge == 1: SCF only (should be 0 - all SCF years should have macro data)
* _merge == 2: Macro only (expected - many years without SCF surveys)
* _merge == 3: Matched (this is what we want)

* Verify all SCF observations matched
assert _merge != 1

* Keep only matched observations (drop macro-only years)
keep if _merge == 3
drop _merge

di as text _newline "Merge successful: all SCF observations matched with macro lags."

/*==============================================================================
    Step 3: Calculate Experience-Weighted Returns
    
    M&N Formula: A(lambda, age) = sum over k=1 to age of: w(k,lambda) * R(t-k)
    where w(k,lambda) = (age-k)^lambda / sum of all weights
    
    Lambda controls how much to weight recent vs distant past:
    - Lambda = 0: Equal weights (simple average)
    - Lambda > 0: More weight on recent experiences
==============================================================================*/

* We'll calculate for multiple lambda values
* M&N estimate lambda around 1-2

foreach lam in 0 1 1.5 2 3 {
    
    * Create valid Stata variable name (replace . with _)
    local lam_name = subinstr("`lam'", ".", "_", .)
    
    di as text _newline "Calculating experience with lambda = `lam'..."
    
    * Initialize numerator and denominator for weighted average
    gen double W_sum_returns_`lam_name' = 0
    gen double W_sum_pos_`lam_name' = 0
    gen double W_sum_neg_`lam_name' = 0
    gen double W_sum_weights_`lam_name' = 0
    
    * Loop through each possible lag (1 to 90 years of history)
    * k=1 means 1 year ago (last year's return)
    * 
    * Note on birth year handling:
    * Condition "age > k" excludes the exact birth year (e.g., age 30 stops at lag 29)
    * - For lambda > 0: Birth year weight = (age-age)^lambda = 0, so exclusion doesn't matter
    * - For lambda = 0: Excludes one data point, but methodologically sound
    *   (newborns don't "experience" market returns)
    forvalues k = 1/90 {
        
        * Weight for lag k: (age - k)^lambda
        * Only include if person was alive k years ago (age > k)
        * AND if the return data exists for that year
        
        * Add to weighted sum of returns
        quietly replace W_sum_returns_`lam_name' = W_sum_returns_`lam_name' + ///
            (((age - `k')^`lam') * R_lag`k') if age > `k' & R_lag`k' != .
        
        * Add to weighted sum of gains
        quietly replace W_sum_pos_`lam_name' = W_sum_pos_`lam_name' + ///
            (((age - `k')^`lam') * R_pos_lag`k') if age > `k' & R_pos_lag`k' != .
        
        * Add to weighted sum of losses
        quietly replace W_sum_neg_`lam_name' = W_sum_neg_`lam_name' + ///
            (((age - `k')^`lam') * R_neg_lag`k') if age > `k' & R_neg_lag`k' != .
        
        * Add to sum of weights (only when return exists)
        quietly replace W_sum_weights_`lam_name' = W_sum_weights_`lam_name' + ///
            ((age - `k')^`lam') if age > `k' & R_lag`k' != .
    }
    
    * Calculate final experience measures (weighted averages)
    gen experience_`lam_name' = W_sum_returns_`lam_name' / W_sum_weights_`lam_name'
    gen experience_pos_`lam_name' = W_sum_pos_`lam_name' / W_sum_weights_`lam_name'
    gen experience_neg_`lam_name' = W_sum_neg_`lam_name' / W_sum_weights_`lam_name'
    
    * Label variables
    label variable experience_`lam_name' "Experienced Stock Return (lambda=`lam')"
    label variable experience_pos_`lam_name' "Experienced Gains (lambda=`lam')"
    label variable experience_neg_`lam_name' "Experienced Losses (lambda=`lam')"
    
    * Drop intermediate variables
    drop W_sum_returns_`lam_name' W_sum_pos_`lam_name' W_sum_neg_`lam_name' W_sum_weights_`lam_name'
}

/*==============================================================================
    Step 4: Verify Experience Calculations
==============================================================================*/

di as text _newline "=== EXPERIENCE VARIABLE SUMMARY ==="

summarize experience_* 

di as text _newline "--- Experience by Year (lambda=1) ---"
table year, statistic(mean experience_1) statistic(sd experience_1)

di as text _newline "--- Experience by Age Groups (lambda=1) ---"
gen age_group = floor(age/10)*10
table age_group, statistic(mean experience_1) statistic(mean experience_pos_1) statistic(mean experience_neg_1)
drop age_group

/*==============================================================================
    Step 5: Drop Lag Variables and Save Final Dataset
==============================================================================*/

* Drop the 270 lag variables (no longer needed)
drop R_lag* R_pos_lag* R_neg_lag*

* Final variable check
describe, short
summarize

* Save final cleaned dataset
save "${cleaned}\scf_final.dta", replace

di as text _newline "=============================================="
di as text "       FINAL DATASET CREATED"
di as text "=============================================="
di as text "File: ${cleaned}\scf_final.dta"
di as text "Observations: " _N
di as text "Variables: " c(k)
di as text _newline "Experience variables created:"
di as text "  - experience_0 (equal weights)"
di as text "  - experience_1 (lambda=1)"
di as text "  - experience_2 (lambda=2)"
di as text "  - experience_3 (lambda=3)"
di as text "  - Plus positive/negative versions for each"





/*========================Testing mistakes=======================*/

clear all
set more off

global temp "C:\Users\chb26\OneDrive\Desktop\EME\Dataset\Temp"
global cleaned "C:\Users\chb26\OneDrive\Desktop\EME\Dataset\Cleaned"

* Check what years are in SCF pooled data
use "${temp}\scf_pooled.dta", clear
di as text "=== Years in SCF Data ==="
tab year

* Check what years are in macro_lags
use "${cleaned}\macro_lags.dta", clear
di as text _newline "=== Years in Macro Lags ==="
summarize year
di as text "Min year: " r(min)
di as text "Max year: " r(max)
tab year if year >= 1989 & year <= 2019

* Now do the merge and see which observations don't match
use "${temp}\scf_pooled.dta", clear
merge m:1 year using "${cleaned}\macro_lags.dta"

di as text _newline "=== Merge Results ==="
tab _merge

di as text _newline "=== Unmatched by Year ==="
tab year if _merge != 3

di as text _newline "=== Unmatched Observations Detail ==="
list year yy1 y1 if _merge != 3 in 1/20