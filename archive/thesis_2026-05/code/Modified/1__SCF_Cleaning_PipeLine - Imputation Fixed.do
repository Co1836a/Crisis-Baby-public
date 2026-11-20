/*==============================================================================
    SCF Cleaning Pipeline (Updated)
    
    Changes from previous version:
    1. Total equity now uses Fed's 'equity' variable (includes retirement accounts)
       -- This matches M&N's headline definition
    2. Taxable equity kept as separate variable for robustness test
    3. Retirement equity = total - taxable, for account split analysis
    4. Additional controls: number of children, has_db_pension, has_dc_pension,
       retired dummy, self-employed dummy
    5. Keeps 'equity' (the Fed aggregate) alongside component variables
    
    Produces single output: scf[YEAR]_clean.dta
==============================================================================*/

/*------------------------------------------------------------------------------
    *** CHANGE THESE FOR EACH YEAR ***
------------------------------------------------------------------------------*/
local year = 1989                         // <-- CHANGE: Survey year
local yy = "89"                            // <-- CHANGE: Two-digit year
local raw_folder = "1989"                  // <-- CHANGE: Folder name in Raw\SCF\

/*------------------------------------------------------------------------------*/

clear all
set more off

* Define paths
global raw "C:\Users\chb26\OneDrive\Desktop\EME\Dataset\Raw\SCF\\`raw_folder'"
global cleaned "C:\Users\chb26\OneDrive\Desktop\EME\Dataset\Cleaned"
global temp "C:\Users\chb26\OneDrive\Desktop\EME\Dataset\Temp"

/*==============================================================================
    Step 1: Load and Prepare CPI Data
==============================================================================*/

import delimited "${cleaned}\Shiller_cleaned.csv", clear

gen year = floor(date)
collapse (mean) cpi, by(year)

summ cpi if year == 2019
local cpi_2019 = r(mean)

tempfile cpi_data
save `cpi_data', replace

/*==============================================================================
    Step 2: Extract Variables from Full Public Data
    
    We need x3014 (risk tolerance) and x3822 (stock mutual funds) which
    are not in the summary extract.
==============================================================================*/

use yy1 y1 x3014 x3822 using "${raw}\p`yy'i6.dta", clear

rename x3014 risk_tolerance
rename x3822 stock_mutual_funds

tempfile scf_extract
save `scf_extract', replace

/*==============================================================================
    Step 3: Merge with Summary Extract
==============================================================================*/

use "${raw}\rscfp`year'.dta", clear

merge 1:1 yy1 y1 using `scf_extract'
assert _merge == 3
drop _merge

/*==============================================================================
    Step 4: Inflation Adjustment
==============================================================================*/

gen year = `year'
merge m:1 year using `cpi_data', keep(master match) nogen

* Household-level variables in real 2019 dollars
gen real_income   = income   * (`cpi_2019' / cpi)
gen real_networth = networth * (`cpi_2019' / cpi)
gen real_liq      = liq      * (`cpi_2019' / cpi)
gen real_fin      = fin      * (`cpi_2019' / cpi)

* Total equity from the Fed's summary variable (includes retirement accounts)
gen real_total_equity = equity * (`cpi_2019' / cpi)

* Taxable equity components (directly held stocks + stock portion of mutual funds)
gen real_stocks             = stocks             * (`cpi_2019' / cpi)
gen real_stock_mutual_funds = stock_mutual_funds * (`cpi_2019' / cpi)

drop cpi

/*==============================================================================
    Step 5: Construct Dependent Variables
==============================================================================*/

* --- A. Equity components ---
gen real_taxable_equity = real_stocks + real_stock_mutual_funds

gen real_retirement_equity = real_total_equity - real_taxable_equity
replace real_retirement_equity = 0 if real_retirement_equity < 0

* --- B. TOTAL equity measures (M&N headline, includes retirement) ---
gen stock_participation = (real_total_equity > 0)

gen risky_share = .
replace risky_share = real_total_equity / real_fin if real_fin > 0
replace risky_share = 1 if risky_share > 1 & risky_share != .

* --- C. TAXABLE equity measures (directly held + stock mutual funds) ---
gen taxable_participation = (real_taxable_equity > 0)

gen taxable_risky_share = .
replace taxable_risky_share = real_taxable_equity / real_liq if real_liq > 0
replace taxable_risky_share = 1 if taxable_risky_share > 1 & taxable_risky_share != .

* --- D. RETIREMENT equity measures ---
gen retirement_participation = (real_retirement_equity > 0)

gen retirement_risky_share = .
replace retirement_risky_share = real_retirement_equity / real_fin if real_fin > 0
replace retirement_risky_share = 1 if retirement_risky_share > 1 & retirement_risky_share != .

/*==============================================================================
    Step 6: Construct Control Variables
==============================================================================*/

* Race: White dummy
gen race_white = (race == 1)

* Education dummies (base category: no high school)
gen educ_nohs    = (educ < 12)
gen educ_hs      = (educ == 12)
gen educ_somecol = (educ == 13)
gen educ_college = (educ == 14)

* Log transforms (will be re-done after winsorization in merge step,
* but useful for intermediate checks)
gen log_income = ln(real_income + 1)
gen log_liq    = ln(real_liq + 1)

* Number of children (continuous, for M&N specification)
* 'kids' in summary extract is already number of children
* Also create squared term
gen kids_sq = kids^2

* Retirement dummy
gen retired = (lf == 0)  // lf==0 is "not working" -- check your codebook
* Note: In some SCF waves, retired is coded differently.
* If 'lf' doesn't capture retirement well, you can also check:
*   retired = (occat1 == 4)  -- which means "not working/retired" in some years
* Verify against your codebook and adjust if needed.

* Self-employed dummy (M&N sometimes separate this)
gen self_employed = (occat1 == 2)  // occat1==2 is self-employed in SCF

* Pension plan indicators
* dbplant = 1 if has defined benefit pension plan (available in summary extract)
* In the summary extract, these may be named differently by year.
* The key variables are:
*   - dbplant (defined benefit plan indicator)
*   - dcplant (defined contribution plan indicator)
* If these exist in your summary extract, use them directly:
capture gen has_db_pension = (dbplant == 1) if dbplant != .
gen has_dc_pension = (thrift > 0) if thrift != .

* If dbplant/dcplant don't exist in your extract, create placeholders:
capture confirm variable has_db_pension
if _rc != 0 {
    gen has_db_pension = .
    di as error "WARNING: dbplant not found in `year' data. has_db_pension set to missing."
}
capture confirm variable has_dc_pension
if _rc != 0 {
    gen has_dc_pension = .
    di as error "WARNING: dcplant not found in `year' data. has_dc_pension set to missing."
}

* Percentage of liquid assets in DC/IRA accounts
* This is a control M&N include. Approximate it:
gen pct_liq_in_dc = .
replace pct_liq_in_dc = real_retirement_equity / real_liq if real_liq > 0
replace pct_liq_in_dc = 1 if pct_liq_in_dc > 1 & pct_liq_in_dc != .

/*==============================================================================
    Step 7: Keep Only Required Variables and Save
==============================================================================*/

keep ///
    yy1 y1 wgt ///
    stock_participation taxable_participation retirement_participation ///
    risky_share taxable_risky_share retirement_risky_share ///
    real_total_equity real_taxable_equity real_retirement_equity real_liq real_fin ///
    age income networth ///
    real_income real_networth ///
    log_income log_liq ///
    educ_nohs educ_hs educ_somecol educ_college ///
    race_white ///
    married kids kids_sq lf occat1 ///
    retired self_employed ///
    has_db_pension has_dc_pension pct_liq_in_dc ///
    risk_tolerance  /*  iinternet  */ ///
    year

/* Add iinternet (only exists in 1998+ rscfp files)*/
capture confirm variable iinternet
if _rc != 0 {
    gen iinternet = .
}
label var iinternet "Uses internet for investing decisions (1=Yes)"

	
	


* Label key variables
label variable year "Survey Year"
label variable stock_participation "Stock Participation - Total (1=Yes)"
label variable taxable_participation "Stock Participation - Taxable Only (1=Yes)"
label variable retirement_participation "Stock Participation - Retirement Only (1=Yes)"
label variable risky_share "Risky Share - Total Equity/Liquid Assets"
label variable taxable_risky_share "Risky Share - Taxable Equity/Liquid Assets"
label variable retirement_risky_share "Risky Share - Retirement Equity/Liquid Assets"
label variable real_total_equity "Total Equity incl. Retirement (Real 2019 $)"
label variable real_taxable_equity "Taxable Equity Only (Real 2019 $)"
label variable real_retirement_equity "Retirement Equity Only (Real 2019 $)"
label variable real_liq "Liquid Assets (Real 2019 $)"
label variable real_income "Household Income (Real 2019 $)"
label variable real_networth "Net Worth (Real 2019 $)"
label variable log_income "Log Real Income"
label variable log_liq "Log Real Liquid Assets"
label variable race_white "White Non-Hispanic (1=Yes)"
label variable educ_nohs "Education: No High School"
label variable educ_hs "Education: High School"
label variable educ_somecol "Education: Some College"
label variable educ_college "Education: College+"
label variable kids "Number of Children"
label variable kids_sq "Number of Children Squared"
label variable retired "Retired (1=Yes)"
label variable self_employed "Self-Employed (1=Yes)"
label variable risk_tolerance "Risk Tolerance (1-4)"
label variable pct_liq_in_dc "Pct of Liquid Assets in DC/IRA"

* Final checks
describe
summarize

save "${temp}\scf`year'_clean.dta", replace

di as text _newline "=== `year' SCF CLEANING COMPLETE ==="
di as text "Observations: " _N
di as text "Variables: " c(k)
di as text "Saved to: ${temp}\scf`year'_clean.dta"
