/*==============================================================================
    SCF Cleaning Pipeline
    Produces single output: scf[YEAR]_clean.dta
==============================================================================*/

/*------------------------------------------------------------------------------
    *** CHANGE THESE FOR EACH YEAR ***
------------------------------------------------------------------------------*/
local year = 1989                         // <-- CHANGE: Survey year
local yy = "89"                            // <-- CHANGE: Two-digit year (e.g., "16", "13", "10")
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

* Import Shiller data
import delimited "${cleaned}\Shiller_cleaned.csv", clear

* Extract year from decimal date and calculate annual average CPI
gen year = floor(date)
collapse (mean) cpi, by(year)

* Store CPI for 2019 (base year)
summ cpi if year == 2019
local cpi_2019 = r(mean)

* Save as tempfile (not written to disk)
tempfile cpi_data
save `cpi_data', replace

/*==============================================================================
    Step 2: Extract Variables from Full Public Data
==============================================================================*/

* Load only needed variables from Full Public Data
use yy1 y1 x3014 x3822 using "${raw}\p`yy'i6.dta", clear

* Rename variables
rename x3014 risk_tolerance
rename x3822 stock_mutual_funds

* Save as tempfile
tempfile scf_extract
save `scf_extract', replace

/*==============================================================================
    Step 3: Merge with Summary Extract
==============================================================================*/

* Load Summary Extract file
use "${raw}\rscfp`year'.dta", clear

* Merge with extracted variables
merge 1:1 yy1 y1 using `scf_extract'

* Verify all matched
assert _merge == 3
drop _merge

/*==============================================================================
    Step 4: Inflation Adjustment
==============================================================================*/

* Add year and merge CPI
gen year = `year'
merge m:1 year using `cpi_data', keep(master match) nogen

* Create real (inflation-adjusted) variables in 2019 dollars
* Formula: Real Value = Nominal Value × (CPI_2019 / CPI_Year)
gen real_income = income * (`cpi_2019' / cpi)
gen real_networth = networth * (`cpi_2019' / cpi)
gen real_liq = liq * (`cpi_2019' / cpi)
gen real_stocks = stocks * (`cpi_2019' / cpi)
gen real_stock_mutual_funds = stock_mutual_funds * (`cpi_2019' / cpi)

drop cpi

/*==============================================================================
    Step 5: Construct Dependent Variables
==============================================================================*/

* Total Equity
gen real_total_equity = real_stocks + real_stock_mutual_funds

* Stock Participation (Binary)
gen stock_participation = (real_total_equity > 0)

* Risky Share (Equity / Liquid Assets)
gen risky_share = .
replace risky_share = real_total_equity / real_liq if real_liq > 0
replace risky_share = 1 if risky_share > 1 & risky_share != .

* Alternative Risky Share (Equity / Total Financial Assets)
gen real_fin_assets = real_liq + real_total_equity
gen risky_share_fin = .
replace risky_share_fin = real_total_equity / real_fin_assets if real_fin_assets > 0
replace risky_share_fin = 1 if risky_share_fin > 1 & risky_share_fin != .

/*==============================================================================
    Step 6: Construct Control Variables
==============================================================================*/

* Race: White dummy
gen race_white = (race == 1)

* Education dummies
gen educ_nohs    = (educ < 12)
gen educ_hs      = (educ == 12)
gen educ_somecol = (educ > 12 & educ < 16)
gen educ_college = (educ >= 16)

* Log transforms
gen log_income = ln(real_income + 1)
gen log_liq = ln(real_liq + 1)

/*==============================================================================
    Step 7: Keep Only Required Variables and Save
==============================================================================*/

keep ///
    yy1 y1 wgt ///
    stock_participation risky_share risky_share_fin real_total_equity real_liq ///
    age income networth ///
    real_income real_networth ///
    log_income log_liq ///
    educ_nohs educ_hs educ_somecol educ_college ///
    race_white ///
    married kids lf occat1 ///
    risk_tolerance ///
    year

* Label key variables
label variable year "Survey Year"
label variable stock_participation "Stock Market Participation (1=Yes)"
label variable risky_share "Risky Share (Equity/Liquid Assets)"
label variable risky_share_fin "Risky Share (Equity/Financial Assets)"
label variable real_total_equity "Total Equity (Real 2019 $)"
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
label variable risk_tolerance "Risk Tolerance"

* Final checks
describe
summarize

* Save final cleaned dataset
save "${temp}\scf`year'_clean.dta", replace

di as text _newline "=== `year' SCF CLEANING COMPLETE ==="
di as text "Observations: " _N
di as text "Variables: " c(k)
di as text "Saved to: ${temp}\scf`year'_clean.dta"