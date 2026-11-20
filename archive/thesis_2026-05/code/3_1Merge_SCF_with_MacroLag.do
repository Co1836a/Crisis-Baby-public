/* -------------------------------------------------------------------------
   PROJECT: Depression Babies Replication
   FILE:    3_1_Merge_SCF_with_MacroLag.do
   PURPOSE: Merge SCF pooled data with macro lags and calculate experience
   
   Updated: 
   - Winsorize income and liquid assets BY YEAR (not pooled)
   - Regenerate log variables after winsorization
   - Experience calculation includes gains/losses decomposition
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

merge m:1 year using "${cleaned}\macro_lags.dta"

tab _merge
assert _merge != 1
keep if _merge == 3
drop _merge

di as text _newline "Merge successful: all SCF observations matched with macro lags."

/*==============================================================================
    Step 3: Winsorize Income and Liquid Assets BY YEAR
    
    Important: We winsorize within each survey year rather than on the 
    pooled dataset, because income/wealth distributions shift substantially
    between 1989 and 2019. Pooled winsorization would impose inappropriate
    cutoffs across eras.
==============================================================================*/

di as text _newline "=== WINSORIZING INCOME AND LIQUID ASSETS BY YEAR ==="

* Drop old log variables (will regenerate after winsorization)
capture drop log_income log_liq

foreach var in real_income real_liq {
    
    * Get list of survey years
    levelsof year, local(years)
    
    foreach yr of local years {
        quietly summarize `var' if year == `yr' [aw=wgt], detail
        
        local p1 = r(p1)
        local p99 = r(p99)
        
        quietly replace `var' = `p99' if `var' > `p99' & !missing(`var') & year == `yr'
        quietly replace `var' = `p1'  if `var' < `p1'  & !missing(`var') & year == `yr'
    }
    
    di as text "  Winsorized `var' at 1st/99th percentile within each year."
}

* Regenerate log variables after winsorization
gen log_income = ln(real_income + 1)
gen log_liq    = ln(real_liq + 1)

label variable log_income "Log Real Income (winsorized)"
label variable log_liq "Log Real Liquid Assets (winsorized)"

di as text "  Log variables regenerated."

/*==============================================================================
    Step 4: Calculate Experience-Weighted Returns
    
    M&N Formula: A(lambda, age) = sum over k=1 to age of: w(k,lambda) * R(t-k)
    where w(k,lambda) = (age-k)^lambda / sum of all weights
    
    Lambda controls how much to weight recent vs distant past:
    - Lambda = 0: Equal weights (simple average)
    - Lambda > 0: More weight on recent experiences
    
    We calculate for a few key lambda values here. The full grid search
    (0.0 to 5.0 in 0.1 steps) is done in file 3_2.
==============================================================================*/

foreach lam in 0 1 1.5 2 3 {
    
    local lam_name = subinstr("`lam'", ".", "_", .)
    
    di as text _newline "Calculating experience with lambda = `lam'..."
    
    gen double W_sum_returns_`lam_name' = 0
    gen double W_sum_pos_`lam_name' = 0
    gen double W_sum_neg_`lam_name' = 0
    gen double W_sum_weights_`lam_name' = 0
    
    forvalues k = 1/90 {
        
        quietly replace W_sum_returns_`lam_name' = W_sum_returns_`lam_name' + ///
            (((age - `k')^`lam') * R_lag`k') if age > `k' & R_lag`k' != .
        
        quietly replace W_sum_pos_`lam_name' = W_sum_pos_`lam_name' + ///
            (((age - `k')^`lam') * R_pos_lag`k') if age > `k' & R_pos_lag`k' != .
        
        quietly replace W_sum_neg_`lam_name' = W_sum_neg_`lam_name' + ///
            (((age - `k')^`lam') * R_neg_lag`k') if age > `k' & R_neg_lag`k' != .
        
        quietly replace W_sum_weights_`lam_name' = W_sum_weights_`lam_name' + ///
            ((age - `k')^`lam') if age > `k' & R_lag`k' != .
    }
    
    gen experience_`lam_name' = W_sum_returns_`lam_name' / W_sum_weights_`lam_name'
    gen experience_pos_`lam_name' = W_sum_pos_`lam_name' / W_sum_weights_`lam_name'
    gen experience_neg_`lam_name' = W_sum_neg_`lam_name' / W_sum_weights_`lam_name'
    
    label variable experience_`lam_name' "Experienced Stock Return (lambda=`lam')"
    label variable experience_pos_`lam_name' "Experienced Gains (lambda=`lam')"
    label variable experience_neg_`lam_name' "Experienced Losses (lambda=`lam')"
    
    drop W_sum_returns_`lam_name' W_sum_pos_`lam_name' W_sum_neg_`lam_name' W_sum_weights_`lam_name'
}

/*==============================================================================
    Step 5: Verify Experience Calculations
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
    Step 6: Save intermediate dataset (with lags, for grid search file)
==============================================================================*/

* Save version WITH lags for the grid search script (3_2)
save "${temp}\scf_with_lags.dta", replace
di as text "Saved with-lags version for grid search: ${temp}\scf_with_lags.dta"

/*==============================================================================
    Step 7: Drop Lag Variables and Save Final Dataset
==============================================================================*/

drop R_lag* R_pos_lag* R_neg_lag*

describe, short
summarize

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
di as text "  - experience_1_5 (lambda=1.5)"
di as text "  - experience_2 (lambda=2)"
di as text "  - experience_3 (lambda=3)"
di as text "  - Plus positive/negative versions for each"
