/* -------------------------------------------------------------------------
   PROJECT: Depression Babies Replication
   FILE:    04b_generate_all_experience.do
   PURPOSE: Pre-calculate experience variables for all lambda values (0.0-5.0)
            Saves to scf_final_grid.dta for fast grid search
   ------------------------------------------------------------------------- */

clear all
set more off

global temp "C:\Users\chb26\OneDrive\Desktop\EME\Dataset\Temp"
global cleaned "C:\Users\chb26\OneDrive\Desktop\EME\Dataset\Cleaned"

timer clear
timer on 1

* Load data with lags
use "${temp}\scf_with_lags.dta", clear
capture drop experience_*

di as text "Initial observations: " _N

/* =========================================================================
   STEP 1: GENERATE EXPERIENCE FOR ALL LAMBDA VALUES
   
   Lambda grid: 0.0 to 5.0 in steps of 0.1 (51 values)
   
   For each lambda, we create:
   - experience_X_X      (total returns)
   - experience_pos_X_X  (positive returns only)
   - experience_neg_X_X  (negative returns only)
   
   Variable naming: lambda 1.5 -> experience_1_5 (underscore replaces decimal)
   ========================================================================= */

di as text _newline "=========================================================="
di as text "   GENERATING EXPERIENCE VARIABLES FOR LAMBDA 0.0 TO 5.0"
di as text "=========================================================="

* Loop over lambda from 0 to 50 (representing 0.0 to 5.0)
forvalues lam_int = 0/50 {
    
    * Convert to actual lambda value
    local lam = `lam_int' / 10
    
    * Create variable name suffix (replace . with _)
    local lam_name = subinstr("`lam'", ".", "_", .)
    
    * Progress indicator
    if mod(`lam_int', 10) == 0 {
        di as text "Processing lambda = `lam' ..."
    }
    
    * Initialize numerator and denominator
    quietly gen double num_total_`lam_name' = 0
    quietly gen double num_pos_`lam_name' = 0
    quietly gen double num_neg_`lam_name' = 0
    quietly gen double denom_`lam_name' = 0
    
    * Loop through lags (1 to 75 years of history)
    forvalues k = 1/75 {
        
        * Weight = (age - k)^lambda, only if age > k
        * For lambda = 0, weight = 1 for all valid lags
        
        if `lam' == 0 {
            * Lambda = 0: equal weights
            quietly replace num_total_`lam_name' = num_total_`lam_name' + R_lag`k' ///
                if age > `k' & R_lag`k' != .
            quietly replace num_pos_`lam_name' = num_pos_`lam_name' + R_pos_lag`k' ///
                if age > `k' & R_pos_lag`k' != .
            quietly replace num_neg_`lam_name' = num_neg_`lam_name' + R_neg_lag`k' ///
                if age > `k' & R_neg_lag`k' != .
            quietly replace denom_`lam_name' = denom_`lam_name' + 1 ///
                if age > `k' & R_lag`k' != .
        }
        else {
            * Lambda > 0: declining weights
            quietly replace num_total_`lam_name' = num_total_`lam_name' + ///
                (((age - `k')^`lam') * R_lag`k') if age > `k' & R_lag`k' != .
            quietly replace num_pos_`lam_name' = num_pos_`lam_name' + ///
                (((age - `k')^`lam') * R_pos_lag`k') if age > `k' & R_pos_lag`k' != .
            quietly replace num_neg_`lam_name' = num_neg_`lam_name' + ///
                (((age - `k')^`lam') * R_neg_lag`k') if age > `k' & R_neg_lag`k' != .
            quietly replace denom_`lam_name' = denom_`lam_name' + ///
                ((age - `k')^`lam') if age > `k' & R_lag`k' != .
        }
    }
    
    * Calculate final experience (weighted average)
    quietly gen experience_`lam_name' = num_total_`lam_name' / denom_`lam_name' ///
        if denom_`lam_name' > 0
    quietly gen experience_pos_`lam_name' = num_pos_`lam_name' / denom_`lam_name' ///
        if denom_`lam_name' > 0
    quietly gen experience_neg_`lam_name' = num_neg_`lam_name' / denom_`lam_name' ///
        if denom_`lam_name' > 0
    
    * Label variables
    label variable experience_`lam_name' "Experienced Return (lambda=`lam')"
    label variable experience_pos_`lam_name' "Experienced Gains (lambda=`lam')"
    label variable experience_neg_`lam_name' "Experienced Losses (lambda=`lam')"
    
    * Drop intermediate variables
    quietly drop num_total_`lam_name' num_pos_`lam_name' num_neg_`lam_name' denom_`lam_name'
}

di as text "Experience variables created for 51 lambda values."

/* =========================================================================
   STEP 2: DROP LAG VARIABLES (No longer needed)
   ========================================================================= */

di as text _newline "Dropping R_lag* variables..."
drop R_lag* R_pos_lag* R_neg_lag*

/* =========================================================================
   STEP 3: VERIFICATION
   ========================================================================= */

di as text _newline "=========================================================="
di as text "                    VERIFICATION"
di as text "=========================================================="

* Check a few lambda values
di as text _newline "Sample statistics for selected lambda values:"
di as text ""

di as text "--- Lambda = 0 (Equal Weights) ---"
summarize experience_0 experience_pos_0 experience_neg_0

di as text _newline "--- Lambda = 1 (Linear Decay) ---"
summarize experience_1 experience_pos_1 experience_neg_1

di as text _newline "--- Lambda = 1.5 (M&N Ballpark) ---"
summarize experience_1_5 experience_pos_1_5 experience_neg_1_5

di as text _newline "--- Lambda = 3 (Strong Recency) ---"
summarize experience_3 experience_pos_3 experience_neg_3

* Verify that higher lambda = more weight on recent returns
* So experience should be more volatile (higher SD) with higher lambda
di as text _newline "Standard Deviation by Lambda (should increase with lambda):"
di as text "  Lambda 0:   " %6.4f r(sd)
quietly summarize experience_0
local sd0 = r(sd)
quietly summarize experience_1
local sd1 = r(sd)
quietly summarize experience_2
local sd2 = r(sd)
quietly summarize experience_3
local sd3 = r(sd)
di as text "  Lambda 0:   " %6.4f `sd0'
di as text "  Lambda 1:   " %6.4f `sd1'
di as text "  Lambda 2:   " %6.4f `sd2'
di as text "  Lambda 3:   " %6.4f `sd3'

/* =========================================================================
   STEP 4: SAVE FINAL DATASET
   ========================================================================= */

di as text _newline "=========================================================="
di as text "                    SAVING DATASET"
di as text "=========================================================="

describe, short
di as text ""
di as text "Final observations: " _N
di as text "Final variables: " c(k)

compress
save "${cleaned}\scf_final_grid.dta", replace

timer off 1
timer list 1

di as text _newline "=========================================================="
di as text "                    COMPLETE"
di as text "=========================================================="
di as text "Saved to: ${cleaned}\scf_final_grid.dta"
di as text ""
di as text "Experience variables created:"
di as text "  - experience_X_X      (51 variables, lambda 0.0 to 5.0)"
di as text "  - experience_pos_X_X  (51 variables, positive returns)"
di as text "  - experience_neg_X_X  (51 variables, negative returns)"
di as text ""
di as text "Total new variables: 153"
di as text "=========================================================="