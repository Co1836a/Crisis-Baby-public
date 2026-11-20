/*==============================================================================
    RA-9 (UPDATED): Grid Search for Lambda in Extension Specifications
    
    Updated for FM-corrected specification:
      - Controls: i.year#c.log_liq, i.age, with [pw=wgt]
      - Baseline lambda = 1.0 (not 0.6)
      - Output path: \Modified
    
    Requires: scf_final_grid.dta
==============================================================================*/

clear all
set more off

global cleaned "C:\Users\chb26\OneDrive\Desktop\EME\Dataset\Cleaned"
global output  "C:\Users\chb26\OneDrive\Desktop\EME\Output\Modified"

capture mkdir "$output"

log using "${output}\RA_9.log", replace text

timer clear
timer on 1

/*==============================================================================
    Load Data — Implicate 1 only (for grid search speed)
==============================================================================*/

use "${cleaned}\scf_final_grid.dta", clear

capture drop implicate
gen implicate = mod(y1, 10)
keep if implicate == 1

capture drop age_sq log_income_sq log_liq_sq married_d
gen age_sq        = age^2
gen log_income_sq = log_income^2
gen log_liq_sq    = log_liq^2
gen married_d     = (married == 1)

di as text "Grid search observations (implicate 1): " _N

* FM-corrected controls
global controls_part "log_income log_income_sq i.year#c.log_liq i.year#c.log_liq_sq i.age educ_hs educ_somecol educ_college married_d kids kids_sq race_white retired self_employed has_db_pension has_dc_pension i.year"


/*##############################################################################
    PART 1: ASYMMETRIC MODEL — Grid Search over Lambda
##############################################################################*/

di as text _newline "=========================================================="
di as text "    GRID SEARCH: ASYMMETRIC MODEL (Gains + Losses)"
di as text "=========================================================="

tempname res_asym
postfile `res_asym' lambda ll_asym beta_gains se_gains beta_losses se_losses ///
    using "${output}\grid_search_asymmetric.dta", replace

local failed_lambdas = 0

forvalues lam_int = 0/50 {
    local lam = `lam_int' / 10
    local lam_name = subinstr("`lam'", ".", "_", .)
    
    if mod(`lam_int', 10) == 0 {
        di as text "  Asymmetric grid: lambda = `lam' ..."
    }
    
    * Check if variables exist at this lambda
    capture confirm variable experience_pos_`lam_name'
    if _rc != 0 {
        local failed_lambdas = `failed_lambdas' + 1
        continue
    }
    
    capture confirm variable experience_neg_`lam_name'
    if _rc != 0 {
        local failed_lambdas = `failed_lambdas' + 1
        continue
    }
    
    quietly probit stock_participation ///
        experience_pos_`lam_name' experience_neg_`lam_name' ///
        $controls_part [pw=wgt], robust
    
    local ll     = e(ll)
    local b_g    = _b[experience_pos_`lam_name']
    local se_g   = _se[experience_pos_`lam_name']
    local b_l    = _b[experience_neg_`lam_name']
    local se_l   = _se[experience_neg_`lam_name']
    
    post `res_asym' (`lam') (`ll') (`b_g') (`se_g') (`b_l') (`se_l')
}

postclose `res_asym'

if `failed_lambdas' > 0 {
    di as text ""
    di as text "  WARNING: `failed_lambdas' lambda values skipped (variables not found)."
    di as text "  If most/all were skipped, you need to regenerate asymmetric experience"
    di as text "  variables at all lambda values in your data prep step."
}

* Find optimal
use "${output}\grid_search_asymmetric.dta", clear
count
if r(N) > 0 {
    gsort -ll_asym
    local opt_lam_asym = lambda[1]
    local opt_ll_asym  = ll_asym[1]
    local opt_bg       = beta_gains[1]
    local opt_bl       = beta_losses[1]
    
    di as text _newline "  ASYMMETRIC MODEL:"
    di as text "    Optimal lambda = " %3.1f `opt_lam_asym'
    di as text "    beta_gains  = " %7.3f `opt_bg'
    di as text "    beta_losses = " %7.3f `opt_bl'
    di as text "    Baseline (symmetric) lambda = 1.0"
    di as text "    Difference = " %3.1f = `opt_lam_asym' - 1.0
}
else {
    di as error "  No asymmetric grid search results. Variables may not exist."
    local opt_lam_asym = .
}


/*##############################################################################
    PART 2: ACCOUNT SPLIT — Grid Search over Lambda
##############################################################################*/

di as text _newline "=========================================================="
di as text "    GRID SEARCH: TAXABLE PARTICIPATION"
di as text "=========================================================="

use "${cleaned}\scf_final_grid.dta", clear
capture drop implicate
gen implicate = mod(y1, 10)
keep if implicate == 1

capture drop age_sq log_income_sq log_liq_sq married_d
gen age_sq        = age^2
gen log_income_sq = log_income^2
gen log_liq_sq    = log_liq^2
gen married_d     = (married == 1)

tempname res_tax
postfile `res_tax' lambda ll_tax beta_tax se_tax ///
    using "${output}\grid_search_taxable.dta", replace

forvalues lam_int = 0/50 {
    local lam = `lam_int' / 10
    local lam_name = subinstr("`lam'", ".", "_", .)
    
    if mod(`lam_int', 10) == 0 {
        di as text "  Taxable grid: lambda = `lam' ..."
    }
    
    quietly probit taxable_participation experience_`lam_name' ///
        $controls_part [pw=wgt], robust
    
    local ll   = e(ll)
    local beta = _b[experience_`lam_name']
    local se   = _se[experience_`lam_name']
    
    post `res_tax' (`lam') (`ll') (`beta') (`se')
}

postclose `res_tax'

use "${output}\grid_search_taxable.dta", clear
gsort -ll_tax
local opt_lam_tax  = lambda[1]
local opt_beta_tax = beta_tax[1]

di as text _newline "  TAXABLE PARTICIPATION:"
di as text "    Optimal lambda = " %3.1f `opt_lam_tax'
di as text "    beta = " %7.3f `opt_beta_tax'
di as text "    Baseline lambda = 1.0, difference = " %3.1f = `opt_lam_tax' - 1.0


di as text _newline "=========================================================="
di as text "    GRID SEARCH: RETIREMENT PARTICIPATION"
di as text "=========================================================="

use "${cleaned}\scf_final_grid.dta", clear
capture drop implicate
gen implicate = mod(y1, 10)
keep if implicate == 1

capture drop age_sq log_income_sq log_liq_sq married_d
gen age_sq        = age^2
gen log_income_sq = log_income^2
gen log_liq_sq    = log_liq^2
gen married_d     = (married == 1)

tempname res_ret
postfile `res_ret' lambda ll_ret beta_ret se_ret ///
    using "${output}\grid_search_retirement.dta", replace

forvalues lam_int = 0/50 {
    local lam = `lam_int' / 10
    local lam_name = subinstr("`lam'", ".", "_", .)
    
    if mod(`lam_int', 10) == 0 {
        di as text "  Retirement grid: lambda = `lam' ..."
    }
    
    quietly probit retirement_participation experience_`lam_name' ///
        $controls_part [pw=wgt], robust
    
    local ll   = e(ll)
    local beta = _b[experience_`lam_name']
    local se   = _se[experience_`lam_name']
    
    post `res_ret' (`lam') (`ll') (`beta') (`se')
}

postclose `res_ret'

use "${output}\grid_search_retirement.dta", clear
gsort -ll_ret
local opt_lam_ret  = lambda[1]
local opt_beta_ret = beta_ret[1]

di as text _newline "  RETIREMENT PARTICIPATION:"
di as text "    Optimal lambda = " %3.1f `opt_lam_ret'
di as text "    beta = " %7.3f `opt_beta_ret'
di as text "    Baseline lambda = 1.0, difference = " %3.1f = `opt_lam_ret' - 1.0

/*==============================================================================
    SUMMARY
==============================================================================*/

timer off 1
timer list 1

di as text _newline "=========================================================="
di as text "    RA-9: EXTENSION GRID SEARCH SUMMARY"
di as text "=========================================================="
di as text ""
di as text "  Specification             Optimal Lambda    Baseline    Difference"
di as text "  -------------------------------------------------------------------"
di as text "  Symmetric participation       1.0             1.0          0.0"
if `opt_lam_asym' != . {
    di as text "  Asymmetric (gains+losses)     " %3.1f `opt_lam_asym' "             1.0          " %3.1f = `opt_lam_asym' - 1.0
}
else {
    di as text "  Asymmetric (gains+losses)     [SKIPPED — variables not available]"
}
di as text "  Taxable participation         " %3.1f `opt_lam_tax' "             1.0          " %3.1f = `opt_lam_tax' - 1.0
di as text "  Retirement participation      " %3.1f `opt_lam_ret' "             1.0          " %3.1f = `opt_lam_ret' - 1.0
di as text "  -------------------------------------------------------------------"
di as text ""
di as text "  Rule of thumb: if difference <= 0.2, using lambda=1.0 is justified."
di as text "  If difference > 0.2, report both lambdas or use the spec-specific one."
di as text "=========================================================="


log close