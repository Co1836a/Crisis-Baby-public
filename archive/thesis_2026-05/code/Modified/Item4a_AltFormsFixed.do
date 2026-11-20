/*==============================================================================
    ITEM 4a: ALTERNATIVE FIXED-FORM WEIGHTING FUNCTIONS
    
    Tests whether the specific choice of M&N's power-function weighting matters
    by re-estimating lambda-equivalent parameters under two alternative
    monotonically-declining functional forms:
    
      (1) EXPONENTIAL DECAY:   w(k) = exp(-rho * k) / sum(exp(-rho * j))
          Parameter rho in [0, 2]. rho=0 is equal weighting, higher rho = more
          recency bias.
      
      (2) HYPERBOLIC:          w(k) = 1 / (1 + h * k) / sum(1 / (1 + h * j))
          Parameter h in [0, 2]. h=0 is equal weighting, higher h = more
          recency bias.
    
    The M&N power function w(k, lambda) = (age - k)^lambda / sum(...) already
    computed in `experience_X` variables serves as the baseline for comparison.
    
    For each functional form and each sample (pooled, pre-2008, post-2008),
    runs a 41-point grid search (0.0 to 2.0 in steps of 0.05) on implicate 1
    to find the optimal parameter, then reports the log-likelihood at the
    optimum for comparison with M&N's power function.
    
    DECISION RULE:
      If the exponential/hyperbolic optimum LLs are within ~1-2 of the power
      function LL, the functional form is robust. If one clearly dominates,
      report it as a sensitivity finding.
    
    Requires:
      - scf_final_grid.dta (main dataset)
      - Shiller_cleaned.csv (annual real returns)
      - Block B grid-search log-likelihoods for the power function baseline
        (hard-coded below as `ll_power_*`; update if re-run at lambda = 1.0)
    
    Produces:
      item4a_alt_forms_results.dta   — results by (sample, form, parameter)
      item4a_alt_forms_comparison.csv — summary for thesis
==============================================================================*/

clear all
set more off
set matsize 11000

global cleaned "C:\Users\chb26\OneDrive\Desktop\EME\Dataset\Cleaned"
global output  "C:\Users\chb26\OneDrive\Desktop\EME\Output\Modified"

capture mkdir "$output"
capture log close
log using "${output}\item4a_alt_forms.log", replace text

timer clear
timer on 99

/*==============================================================================
    STEP 1: LOAD ANNUAL REAL STOCK RETURNS
==============================================================================*/

local returns_file "${cleaned}\Shiller_cleaned.csv"

capture confirm file "`returns_file'"
if _rc != 0 {
    di as error "ERROR: Shiller returns file not found at `returns_file'"
    exit 601
}

tempfile rets
import delimited "`returns_file'", clear varnames(1)
gen year = floor(date)
keep year realstockreturn
rename realstockreturn real_ret
drop if missing(year) | missing(real_ret)
rename year ret_year
rename real_ret r
sort ret_year
save `rets'

quietly summ ret_year
di as text "Returns loaded: " r(min) " to " r(max) "  (N = " _N ")"

/*==============================================================================
    STEP 2: BUILD ALTERNATIVE EXPERIENCE VARIABLES BY (age, year) CELL
    
    For each (age, year) and each parameter value on our grid, compute the
    weighted average return under the exponential and hyperbolic forms.
    
    Grid: 41 points, [0.0, 2.0], step 0.05.
==============================================================================*/

use "${cleaned}\scf_final_grid.dta", clear

capture drop implicate
gen implicate = mod(y1, 10)
capture drop age_sq log_income_sq log_liq_sq married_d post2008
gen age_sq        = age^2
gen log_income_sq = log_income^2
gen log_liq_sq    = log_liq^2
gen married_d     = (married == 1)
gen post2008      = (year >= 2010)

tempfile main
save `main'

* Reduce to unique (age, year) cells for fast computation
use `main', clear
keep age year
duplicates drop
local Ncells = _N
di as text "  Unique (age, year) cells: `Ncells'"

gen first_yr = year - age + 1
gen last_yr  = year - 1
gen total_yrs = age - 1

* Pre-create all alternative-form experience variables (41 grid points * 2 forms = 82 vars)
di as text "  Creating 82 alternative-form experience variables..."
forvalues p10 = 0/40 {
    local p_val = `p10' * 0.05
    local p_name = subinstr("`p_val'", ".", "_", .)
    quietly gen exp_form_`p_name' = .
    quietly gen hyp_form_`p_name' = .
}

* Fill in weighted averages for each cell
di as text "  Building weighted experience variables..."
forvalues i = 1/`Ncells' {
    
    if mod(`i', 50) == 0 {
        di as text "    cell `i' / `Ncells'"
    }
    
    local y_i  = year[`i']
    local fy_i = first_yr[`i']
    local ly_i = last_yr[`i']
    local n_i  = total_yrs[`i']
    
    * Load return series into mata vector r_lag, where r_lag[k] = return at lag k years before year_i
    preserve
        use `rets', clear
        quietly keep if ret_year >= `fy_i' & ret_year <= `ly_i'
        sort ret_year
        gen lag = `y_i' - ret_year     /* lag = 1 for last year, = age-1 for birth year */
        mkmat r lag, matrix(RLAG)
    restore
    
    scalar n_ret = rowsof(RLAG)
    if n_ret == 0 continue
    
    /*----------------------------------------------------------
        For each parameter value, compute sum(w(k) * R_{t-k})
        with normalised weights w(k).
    ----------------------------------------------------------*/
    forvalues p10 = 0/40 {
        local p_val = `p10' * 0.05
        local p_name = subinstr("`p_val'", ".", "_", .)
        
        /* Exponential form: w_raw(k) = exp(-rho * k) */
        local num_exp = 0
        local den_exp = 0
        forvalues j = 1/`=n_ret' {
            local k_j = RLAG[`j', 2]
            local r_j = RLAG[`j', 1]
            local w_j = exp(-`p_val' * `k_j')
            local num_exp = `num_exp' + `w_j' * `r_j'
            local den_exp = `den_exp' + `w_j'
        }
        if `den_exp' > 0 {
            local exp_mean = `num_exp' / `den_exp'
            quietly replace exp_form_`p_name' = `exp_mean' in `i'
        }
        
        /* Hyperbolic form: w_raw(k) = 1/(1 + h*k) */
        local num_hyp = 0
        local den_hyp = 0
        forvalues j = 1/`=n_ret' {
            local k_j = RLAG[`j', 2]
            local r_j = RLAG[`j', 1]
            local w_j = 1 / (1 + `p_val' * `k_j')
            local num_hyp = `num_hyp' + `w_j' * `r_j'
            local den_hyp = `den_hyp' + `w_j'
        }
        if `den_hyp' > 0 {
            local hyp_mean = `num_hyp' / `den_hyp'
            quietly replace hyp_form_`p_name' = `hyp_mean' in `i'
        }
    }
    
    capture matrix drop RLAG
}

keep age year exp_form_* hyp_form_*
tempfile altvars
save `altvars'

* Merge back into main dataset
use `main', clear
merge m:1 age year using `altvars', keep(match) nogen
di as text "  Alt-form variables merged."

/*==============================================================================
    STEP 3: GRID SEARCH FOR EACH (sample, form)
==============================================================================*/

global controls_part "log_income log_income_sq i.year#c.log_liq i.year#c.log_liq_sq i.age educ_hs educ_somecol educ_college married_d kids kids_sq race_white retired self_employed has_db_pension has_dc_pension i.year"

tempname results
postfile `results' str10 sample str10 form param ll beta se ///
    using "${output}\item4a_alt_forms_results.dta", replace

local sample_list "pooled pre post"

foreach samp of local sample_list {
    
    if "`samp'" == "pooled" local if_cond "1"
    if "`samp'" == "pre"    local if_cond "post2008 == 0"
    if "`samp'" == "post"   local if_cond "post2008 == 1"
    
    di as text _newline "====================================================="
    di as text "  SAMPLE: `samp'"
    di as text "====================================================="
    
    foreach form in exp hyp {
        
        di as text "  --- `form' form ---"
        
        local best_ll   = -1e30
        local best_p    = .
        local best_beta = .
        local best_se   = .
        
        forvalues p10 = 0/40 {
            local p_val = `p10' * 0.05
            local p_name = subinstr("`p_val'", ".", "_", .)
            local varname "`form'_form_`p_name'"
            
            capture confirm variable `varname'
            if _rc != 0 continue
            
            capture quietly probit stock_participation `varname' ///
                $controls_part if implicate == 1 & `if_cond' [pw=wgt], robust
            if _rc != 0 continue
            
            local ll = e(ll)
            local beta = _b[`varname']
            local se = _se[`varname']
            
            post `results' ("`samp'") ("`form'") (`p_val') (`ll') (`beta') (`se')
            
            if `ll' > `best_ll' {
                local best_ll = `ll'
                local best_p = `p_val'
                local best_beta = `beta'
                local best_se = `se'
            }
        }
        
        local best_t = `best_beta' / `best_se'
        di as text "    Optimal `form' parameter = " %5.2f `best_p' ///
            "  LL = " %10.2f `best_ll' ///
            "  beta = " %6.3f `best_beta' ///
            "  (se = " %5.3f `best_se' ", t = " %5.2f `best_t' ")"
    }
}

postclose `results'

/*==============================================================================
    STEP 4: DISPLAY FULL COMPARISON TABLE
    
    Need to compare alternative-form optima against M&N's power function LLs.
    The power function LL at the sample's optimum is computed here using the
    pre-computed experience_X_X variables from your pipeline.
==============================================================================*/

di as text _newline "====================================================="
di as text "  COMPARING WITH M&N POWER FUNCTION"
di as text "====================================================="

* Power function optima from Block B / Block C:
*   pooled: lambda = 1.0  -> variable experience_1
*   pre-2008: lambda = 1.2 -> variable experience_1_2
*   post-2008: lambda = 0.0 -> variable experience_0

foreach samp of local sample_list {
    
    if "`samp'" == "pooled" {
        local if_cond "1"
        local pow_var "experience_1"
        local pow_par = 1.0
    }
    if "`samp'" == "pre" {
        local if_cond "post2008 == 0"
        local pow_var "experience_1_2"
        local pow_par = 1.2
    }
    if "`samp'" == "post" {
        local if_cond "post2008 == 1"
        local pow_var "experience_0"
        local pow_par = 0.0
    }
    
    capture quietly probit stock_participation `pow_var' ///
        $controls_part if implicate == 1 & `if_cond' [pw=wgt], robust
    if _rc == 0 {
        local ll_pow = e(ll)
        local beta_pow = _b[`pow_var']
        local se_pow = _se[`pow_var']
        local t_pow = `beta_pow' / `se_pow'
        di as text "  `samp' power (param=" %3.1f `pow_par' "): LL = " %10.2f `ll_pow' ///
            "  beta = " %6.3f `beta_pow' "  (t = " %5.2f `t_pow' ")"
    }
}

/*==============================================================================
    STEP 5: EXPORT SUMMARY TABLE
==============================================================================*/

use "${output}\item4a_alt_forms_results.dta", clear

* Get the optimum (max LL) for each (sample, form)
bysort sample form (ll): keep if _n == _N
tostring param, gen(param_str) format(%4.2f) force
export delimited using "${output}\item4a_alt_forms_comparison.csv", replace

di as text _newline "====================================================="
di as text "  ITEM 4a: ALT-FORM OPTIMA (sample x form)"
di as text "====================================================="
list sample form param ll beta se, sepby(sample) noobs clean

timer off 99
quietly timer list 99
di as text _newline "  Total runtime: " %6.1f r(t99) " seconds"

log close
