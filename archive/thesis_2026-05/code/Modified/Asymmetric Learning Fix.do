/*##############################################################################
    DIAGNOSTIC: Collinearity of experienced gains and losses
    
    Tests whether the post-2008 asymmetric estimates are identified.
    Reports correlations and VIFs in pooled, pre-2008, and post-2008 samples.
    
    Variables: experience_pos_1, experience_neg_1 (lambda = 1)
##############################################################################*/

di as text _newline "=========================================================="
di as text "    DIAGNOSTIC: A+ and A- COLLINEARITY ACROSS SAMPLES"
di as text "=========================================================="

* If running standalone (not appended to Block D), uncomment these lines:
clear all
set more off
global cleaned "C:\Users\chb26\OneDrive\Desktop\EME\Dataset\Cleaned"
global output  "C:\Users\chb26\OneDrive\Desktop\EME\Output\Modified"
use "${cleaned}\scf_final_grid.dta", clear
capture log close
log using "${output}\asymmetric_learning_fix.log", replace text
capture drop implicate
gen implicate = mod(y1, 10)

* Restrict to implicate 1 for the diagnostic (the key insight is about
* the regressor space, not about implicate-to-implicate variation).
preserve
keep if implicate == 1

* --- Pooled correlation ---
di as text _newline "--- POOLED (1989-2019) ---"
quietly correlate experience_pos_1 experience_neg_1 [aw=wgt]
local rho_pool = r(rho)
di as text "  Correlation: " %7.4f `rho_pool'

quietly regress experience_neg_1 experience_pos_1 [aw=wgt]
local r2_pool = e(r2)
local vif_pool = 1/(1-`r2_pool')
di as text "  R-squared (neg ~ pos): " %7.4f `r2_pool'
di as text "  VIF: " %8.2f `vif_pool'

* --- Pre-2008 correlation ---
di as text _newline "--- PRE-2008 (1989-2007) ---"
quietly correlate experience_pos_1 experience_neg_1 [aw=wgt] if year <= 2007
local rho_pre = r(rho)
di as text "  Correlation: " %7.4f `rho_pre'

quietly regress experience_neg_1 experience_pos_1 [aw=wgt] if year <= 2007
local r2_pre = e(r2)
local vif_pre = 1/(1-`r2_pre')
di as text "  R-squared (neg ~ pos): " %7.4f `r2_pre'
di as text "  VIF: " %8.2f `vif_pre'

* --- Post-2008 correlation ---
di as text _newline "--- POST-2008 (2010-2019) ---"
quietly correlate experience_pos_1 experience_neg_1 [aw=wgt] if year >= 2010
local rho_post = r(rho)
di as text "  Correlation: " %7.4f `rho_post'

quietly regress experience_neg_1 experience_pos_1 [aw=wgt] if year >= 2010
local r2_post = e(r2)
local vif_post = 1/(1-`r2_post')
di as text "  R-squared (neg ~ pos): " %7.4f `r2_post'
di as text "  VIF: " %8.2f `vif_post'

* --- Condition number from the actual probit regressor matrix ---
* This is the cleanest indicator of how the probit sees the collinearity.
* We compute it from the (centred, weighted) covariance matrix of the
* two regressors after partialling out the controls.
di as text _newline "--- CONDITION NUMBER (post-2008 probit regressor space) ---"

quietly probit stock_participation experience_pos_1 experience_neg_1 ///
    $controls_part if implicate == 1 & year >= 2010 [pw=wgt], robust

* Extract the 2x2 submatrix of the variance-covariance matrix
* corresponding to the gain and loss coefficients.
matrix V_full = e(V)

* Find the actual row/column names (probit may prefix with equation name)
local rownames : rownames V_full
di "Matrix row names (first few): `rownames'"

* Try both possible name conventions
capture local cov_b = V_full["experience_pos_1","experience_neg_1"]
if _rc != 0 {
    * Try equation-prefixed names
    local cov_b = V_full["stock_participation:experience_pos_1","stock_participation:experience_neg_1"]
    local var_g = V_full["stock_participation:experience_pos_1","stock_participation:experience_pos_1"]
    local var_l = V_full["stock_participation:experience_neg_1","stock_participation:experience_neg_1"]
}
else {
    local var_g = V_full["experience_pos_1","experience_pos_1"]
    local var_l = V_full["experience_neg_1","experience_neg_1"]
}

local corr_coef = `cov_b' / sqrt(`var_g' * `var_l')
di as text _newline "  Correlation between beta_gains and beta_losses estimates: " %7.4f `corr_coef'

* --- Summary table ---
di as text _newline "=========================================================="
di as text "    SUMMARY: COLLINEARITY DIAGNOSIS"
di as text "=========================================================="
di as text "  Sample        Corr(A+,A-)    R^2       VIF"
di as text "  Pooled        " %7.4f `rho_pool'  "      " %6.4f `r2_pool'  "    " %8.2f `vif_pool'
di as text "  Pre-2008      " %7.4f `rho_pre'   "      " %6.4f `r2_pre'   "    " %8.2f `vif_pre'
di as text "  Post-2008     " %7.4f `rho_post'  "      " %6.4f `r2_post'  "    " %8.2f `vif_post'
di as text ""
di as text "  Coefficient correlation in post-2008 probit: " %7.4f `corr_coef'
di as text "=========================================================="
di as text ""
di as text "  Rule of thumb:"
di as text "    VIF > 10:  collinearity concerning"
di as text "    VIF > 100: severe collinearity (only sum is identified)"
di as text "  Coef correlation < -0.95: classic sign of explosive opposite-sign estimates"
di as text "=========================================================="

restore
log close