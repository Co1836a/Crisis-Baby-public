/*==============================================================================
    RA-3: Non-Parametric Weighting Function (Step-Function Monotonicity Test)
    
    Tests whether the parametric one-parameter weighting function w(k, lambda)
    used in the main analysis is misspecified. Following Malmendier and Nagel
    (2011, Online Appendix E), this script:
    
      1. For each household, divides their lifetime (age 1 to age-1 years
         before the survey) into S equal segments, where S in {2, 3, 4}.
      2. Computes the simple arithmetic mean of real stock returns within
         each segment (segment_1 = earliest, segment_S = most recent).
      3. Enters all S segment averages jointly in the participation probit.
      4. Reports the coefficients and tests for monotonicity.
    
    DECISION RULE:
      If coefficients are monotonically declining (most recent largest, earliest
      smallest), the monotonic one-parameter weighting function of the main
      analysis is supported. If they are non-monotonic (e.g. U-shaped), the
      one-parameter form is misspecified.
    
    SPECIFICATIONS COVERED:
      - Halves (S=2): earliest half, most recent half
      - Thirds (S=3): M&N original — early, middle, recent
      - Quartiles (S=4): Q1, Q2, Q3, Q4 — robustness at finer resolution
    
    SAMPLES:
      - Pooled (1989-2019)
      - Pre-2008 (1989-2007)
      - Post-2008 (2010-2019)
    
    IMPLICATES:
      - All 5, with Rubin's Rules for point estimates and standard errors
    
    Requires: scf_final_grid.dta (from your cleaning pipeline)
              Must contain: age, year, stock_participation, implicate,
              wgt, full control set.
              Will CREATE: segment return variables inside this script,
              from a locally-constructed annual real return series.
              Update the `returns_file` path if you already store annual
              real S&P 500 returns elsewhere.
    
    Produces:
      ra3_stepfunction_results.dta  — coefficient estimates by (sample, spec, segment)
      ra3_stepfunction_results.csv  — CSV export
      ra3_monotonicity_tests.csv    — Wald monotonicity tests
==============================================================================*/

clear all
set more off
set matsize 11000

global cleaned "C:\Users\chb26\OneDrive\Desktop\EME\Dataset\Cleaned"
global output  "C:\Users\chb26\OneDrive\Desktop\EME\Output\Modified"

capture mkdir "$output"
capture log close
log using "${output}\RA_3.log", replace text

/*==============================================================================
    STEP 1: BUILD ANNUAL REAL STOCK-RETURN SERIES
    
    Loads Shiller_cleaned.csv and extracts the `Real Stock Return` column.
    The Date column is in YYYY.01 format; we parse out the year as an integer.
    
    Shiller_cleaned.csv columns:
      Date                   YYYY.01 (e.g. 1872.01, 2019.01)
      CPI                    CPI index
      10-Year Treasury Yield percent
      Real Total Return Price  index level
      Inflation              decimal
      Real Stock Return      decimal (this is what we use)
      Real Bond Return       decimal
      Pos_Ret                = Real Stock Return if positive, else 0
      Neg_Ret                = Real Stock Return if negative, else 0
==============================================================================*/

local returns_file "${cleaned}\Shiller_cleaned.csv"

capture confirm file "`returns_file'"
if _rc != 0 {
    di as error "====================================================="
    di as error "  ERROR: Shiller returns file not found at:"
    di as error "    `returns_file'"
    di as error "  Place Shiller_cleaned.csv in the Cleaned folder."
    di as error "====================================================="
    exit 601
}

di as text "  Loading annual real return series from:"
di as text "    `returns_file'"

tempfile rets

* Import the CSV — Stata auto-detects numeric columns and cleans variable names
* ("Real Stock Return" -> "realstockreturn", "Date" -> "date")
import delimited "`returns_file'", clear varnames(1)

* Peek at variable names after import
di as text "  Variables after import:"
ds

* Extract year from YYYY.01 format (date is auto-parsed as numeric by Stata)
gen year = floor(date)

* Keep only what we need, rename for clarity
keep year realstockreturn
rename realstockreturn real_ret
drop if missing(year) | missing(real_ret)

* Sanity check
quietly summ year
di as text "  Returns sample: " r(min) " to " r(max) "  (N = " _N ")"
quietly summ real_ret
di as text "  Real return: mean = " %5.3f r(mean) "  min = " %5.3f r(min) "  max = " %5.3f r(max)

* Save for the segment-building step
rename year ret_year
rename real_ret r
sort ret_year
save `rets'

di as text "  Annual real return series loaded successfully."

/*==============================================================================
    STEP 2: CONSTRUCT SEGMENT RETURN VARIABLES
    
    For each household i surveyed in year t with age a, we need:
      - segments of the interval [t-a+1, t-1] (birth year through year before survey)
      - for S in {2, 3, 4}, compute simple average real return in each segment
    
    Approach: use Stata's `runningsum`-with-merge trick. Create a cumulative
    annual real return index, then segment boundaries become simple arithmetic.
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

* Start of return history: birth year (t - age + 1 is the first year OF LIFE;
* returns experienced = years t-age+1 to t-1 inclusive, so age-1 annual observations).
* This matches M&N's convention: summation index k = 1 to age-1.
gen first_ret_year = year - age + 1
gen last_ret_year  = year - 1

* Save the main dataset; we will merge in segment averages.
tempfile main
save `main'

* (Returns already loaded as tempfile `rets' in Step 1.)

* For efficiency, compute segment averages for a LIMITED set of (age, year)
* combinations, then merge back. Ages 25-75 and years 1989-2019 produce
* 51 * 11 = 561 cells. Much smaller than 44,473 households * 5 implicates.
use `main', clear
keep age year
duplicates drop
di as text "Unique (age, year) cells: " _N

* For each (age, year), compute mean return in segments of each S
gen first_yr = year - age + 1
gen last_yr  = year - 1
gen total_yrs = age - 1   /* number of return observations */

di as text "  Building segment averages for each (age, year) cell..."
di as text "  Specs: halves (S=2), thirds (S=3), quartiles (S=4)..."

* We compute 2+3+4 = 9 segment variables per cell.
foreach S in 2 3 4 {
    forvalues s = 1/`S' {
        gen seg`S'_`s' = .
    }
}

* Loop over (age, year) cells and fill in segment averages.
* Each loop iteration is fast because we compute a mean of ~25 numbers.
local Ncells = _N
forvalues i = 1/`Ncells' {
    
    if mod(`i', 50) == 0 {
        di as text "    cell `i' / `Ncells'"
    }
    
    local a_i   = age[`i']
    local y_i   = year[`i']
    local fy_i  = first_yr[`i']
    local ly_i  = last_yr[`i']
    local n_i   = total_yrs[`i']
    
    foreach S in 2 3 4 {
        * Integer segment sizes; extras go to the latest segment so that
        * "most recent" always contains at least as many years as "earliest".
        local base_size = floor(`n_i' / `S')
        local remainder = `n_i' - `base_size' * `S'
        
        * Compute boundaries
        local seg_start = `fy_i'
        forvalues s = 1/`S' {
            local size_s = `base_size'
            if `s' > `S' - `remainder' {
                local size_s = `base_size' + 1
            }
            local seg_end = `seg_start' + `size_s' - 1
            
            * Compute mean return in [seg_start, seg_end]
            preserve
                use `rets', clear
                quietly summ r if ret_year >= `seg_start' & ret_year <= `seg_end', meanonly
                local seg_mean = r(mean)
            restore
            
            quietly replace seg`S'_`s' = `seg_mean' in `i'
            local seg_start = `seg_end' + 1
        }
    }
}

* Save segment averages for merging back
keep age year seg2_* seg3_* seg4_*
tempfile segments
save `segments'

* Merge back into main dataset
use `main', clear
merge m:1 age year using `segments', keep(match) nogen

di as text _newline "  Segment variables created. Sample check for age=50, year=2007:"
list age year seg2_1 seg2_2 seg3_1 seg3_2 seg3_3 seg4_1 seg4_2 seg4_3 seg4_4 ///
    if age == 50 & year == 2007 & implicate == 1 in 1/1

/*==============================================================================
    STEP 3: REGRESSION LOOP
    
    For each (sample, spec), run probit on 5 implicates, combine via Rubin's Rules.
    
    6 samples x 3 specs = 18 regressions' worth of Rubin's Rules output.
==============================================================================*/

global controls_part "log_income log_income_sq i.year#c.log_liq i.year#c.log_liq_sq i.age educ_hs educ_somecol educ_college married_d kids kids_sq race_white retired self_employed has_db_pension has_dc_pension i.year"

* Post-file to collect results
tempname results
postfile `results' str10 sample str10 spec segment n_segments ///
    beta se tstat using "${output}\ra3_stepfunction_results.dta", replace

* Post-file for monotonicity tests (Wald)
tempname mtests
postfile `mtests' str10 sample str10 spec str40 hypothesis chi2 df pvalue ///
    using "${output}\ra3_monotonicity_tests.dta", replace

local sample_list "pooled pre post"
local spec_list "halves thirds quarts"

foreach samp of local sample_list {
    
    if "`samp'" == "pooled" local if_cond "1"
    if "`samp'" == "pre"    local if_cond "post2008 == 0"
    if "`samp'" == "post"   local if_cond "post2008 == 1"
    
    di as text _newline "====================================================="
    di as text "  SAMPLE: `samp'    (condition: `if_cond')"
    di as text "====================================================="
    
    foreach spc of local spec_list {
        
        if "`spc'" == "halves" local S = 2
        if "`spc'" == "thirds" local S = 3
        if "`spc'" == "quarts" local S = 4
        
        di as text "  --- `spc' (S = `S') ---"
        
        * Build regressor list
        local regvars ""
        forvalues s = 1/`S' {
            local regvars "`regvars' seg`S'_`s'"
        }
        
        * Collect coefficients across 5 implicates for each segment
        forvalues s = 1/`S' {
            matrix b_seg`s' = J(5, 1, .)
            matrix v_seg`s' = J(5, 1, .)
        }
        
        forvalues m = 1/5 {
            capture quietly probit stock_participation `regvars' ///
                $controls_part if implicate == `m' & `if_cond' [pw=wgt], robust
            
            if _rc != 0 {
                di as error "    Implicate `m' failed for `samp' / `spc'."
                continue
            }
            
            forvalues s = 1/`S' {
                matrix b_seg`s'[`m', 1] = _b[seg`S'_`s']
                matrix v_seg`s'[`m', 1] = (_se[seg`S'_`s'])^2
            }
        }
        
        * Rubin's Rules on each segment coefficient separately
        forvalues s = 1/`S' {
            mata: st_local("b_rr", strofreal(mean(st_matrix("b_seg`s'"))))
            mata: st_local("W_rr", strofreal(mean(st_matrix("v_seg`s'"))))
            mata: st_local("B_rr", strofreal(variance(st_matrix("b_seg`s'"))))
            local V_rr = `W_rr' + (1 + 1/5) * `B_rr'
            local se_rr = sqrt(`V_rr')
            local t_rr  = `b_rr' / `se_rr'
            
            di as text "    segment `s' / `S':  beta = " %7.3f `b_rr' ///
                "  se = " %6.3f `se_rr' "  t = " %5.2f `t_rr'
            
            post `results' ("`samp'") ("`spc'") (`s') (`S') (`b_rr') (`se_rr') (`t_rr')
        }
        
        /*--------------------------------------------------------
            MONOTONICITY TESTS
            
            Test 1 (recent vs earliest): beta(seg_S) = beta(seg_1)
            Test 2 (all segments equal, constant-weighting null):
                   beta(seg_1) = beta(seg_2) = ... = beta(seg_S)
            
            Run on IMPLICATE 1 only (the Wald chi-squared across
            implicates would require combining VCVs; the Rubin's Rules
            point estimates stored above are the headline result).
        --------------------------------------------------------*/
        
        quietly probit stock_participation `regvars' ///
            $controls_part if implicate == 1 & `if_cond' [pw=wgt], robust
        
        * Test 1: recent vs earliest
        capture quietly test seg`S'_`S' = seg`S'_1
        if _rc == 0 {
            local chi2_ends = r(chi2)
            local df_ends   = r(df)
            local p_ends    = r(p)
        }
        else {
            local chi2_ends = .
            local df_ends   = .
            local p_ends    = .
        }
        post `mtests' ("`samp'") ("`spc'") ///
            ("recent = earliest") (`chi2_ends') (`df_ends') (`p_ends')
        
        * Test 2: all segments equal (build constraints one at a time)
        * Stata syntax: `test (a=b) (b=c)' tests the two equalities jointly.
        local eq_cmd ""
        forvalues s = 2/`S' {
            local eq_cmd `"`eq_cmd' (seg`S'_`s' = seg`S'_1)"'
        }
        capture quietly test `eq_cmd'
        if _rc == 0 {
            local chi2_eq = r(chi2)
            local df_eq   = r(df)
            local p_eq    = r(p)
        }
        else {
            local chi2_eq = .
            local df_eq   = .
            local p_eq    = .
        }
        post `mtests' ("`samp'") ("`spc'") ///
            ("all segments equal") (`chi2_eq') (`df_eq') (`p_eq')
    }
}

postclose `results'
postclose `mtests'

/*==============================================================================
    STEP 4: DISPLAY RESULTS AND EXPORT
==============================================================================*/

use "${output}\ra3_stepfunction_results.dta", clear
export delimited using "${output}\ra3_stepfunction_results.csv", replace

di as text _newline "====================================================="
di as text "  RA-3: STEP-FUNCTION COEFFICIENTS (Rubin's Rules)"
di as text "====================================================="

list sample spec segment n_segments beta se tstat, ///
    sepby(sample spec) noobs clean

use "${output}\ra3_monotonicity_tests.dta", clear
export delimited using "${output}\ra3_monotonicity_tests.csv", replace

di as text _newline "====================================================="
di as text "  RA-3: MONOTONICITY TESTS (Implicate 1)"
di as text "====================================================="

list sample spec hypothesis chi2 df pvalue, sepby(sample spec) noobs clean

/*==============================================================================
    STEP 5: MONOTONICITY VERDICT
    
    For each (sample, spec), check point-estimate ordering and print a verdict.
==============================================================================*/

use "${output}\ra3_stepfunction_results.dta", clear

di as text _newline "====================================================="
di as text "  RA-3: POINT-ESTIMATE MONOTONICITY VERDICT"
di as text "====================================================="
di as text ""

levelsof sample, local(samples)
levelsof spec, local(specs)

foreach samp of local samples {
    foreach spc of local specs {
        preserve
            keep if sample == "`samp'" & spec == "`spc'"
            sort segment
            
            quietly summ n_segments, meanonly
            local S = r(max)
            
            * Check strict monotonic decline from most recent to earliest
            * (segment S is most recent, segment 1 is earliest).
            * Monotonic means: beta[S] > beta[S-1] > ... > beta[1]
            local is_mono = 1
            forvalues s = 2/`S' {
                local b_s   = beta[`s']
                local b_sm1 = beta[`=`s'-1']
                if `b_s' < `b_sm1' local is_mono = 0
            }
            
            local b_early  = beta[1]
            local b_recent = beta[`S']
            
            if `is_mono' == 1 {
                di as text "  `samp' / `spc' (S=`S'): MONOTONIC declining weights." ///
                    "  beta(recent)=" %5.2f `b_recent' "  beta(earliest)=" %5.2f `b_early'
            }
            else {
                di as text "  `samp' / `spc' (S=`S'): NON-MONOTONIC." ///
                    "  beta(recent)=" %5.2f `b_recent' "  beta(earliest)=" %5.2f `b_early'
            }
        restore
    }
}

di as text _newline "====================================================="
di as text "  RA-3 COMPLETE"
di as text "====================================================="

log close
