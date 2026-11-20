/*==============================================================================
    SCF 2019 - Extract Key Variables
    Dataset: Full Public Data (p19i6.dta)
==============================================================================*/

clear all
set more off

* Define paths
global raw "C:\Users\chb26\OneDrive\Desktop\EME\Dataset\Raw\SCF\2019"
global temp "C:\Users\chb26\OneDrive\Desktop\EME\Dataset\Temp"

* Open the 2019 Full Public Data file - load ONLY the variables we need
* Note: SCF uses lowercase variable names
use yy1 y1 x3014 x3822 using "${raw}\p19i6.dta", clear

* Label variables for clarity
label variable yy1   "Household ID"
label variable y1    "Implicate ID (1-5)"
label variable x3014 "Risk Tolerance"
label variable x3822 "Stock Mutual Funds"

* Quick inspection
describe
summarize
tab x3014, missing

* Save as temporary file
save "${temp}\scf2019_extract.dta", replace

di as text "2019 SCF extract saved successfully."
di as text "Observations: " _N
di as text "Unique households: " _N/5


/*==============================================================================
    Merge with Summary Extract File
==============================================================================*/

* Load Summary Extract file
use "${raw}\rscfp2019.dta", clear

* Merge 1:1 with the temporary file using yy1 and y1
* Note: Need BOTH yy1 and y1 for unique identification (5 implicates per household)
merge 1:1 yy1 y1 using "${temp}\scf2019_extract.dta"

* Check merge results
tab _merge

* Verify all observations matched
assert _merge == 3
di as text "Merge successful: all observations matched."

* Drop merge indicator
drop _merge

* Save merged dataset
save "${temp}\scf2019_merged.dta", replace

di as text "2019 SCF merged file saved successfully."



/*==============================================================================
    Step 3: Rename Variables and Inflation Adjustment
==============================================================================*/

* Rename variables
rename x3014 risk_tolerance
rename x3822 stock_mutual_funds

* Label renamed variables
label variable risk_tolerance "Risk Tolerance"
label variable stock_mutual_funds "Stock Mutual Funds (Nominal)"

/*------------------------------------------------------------------------------
    Import Shiller CPI data for inflation adjustment
------------------------------------------------------------------------------*/

* Preserve current dataset
preserve

* Import Shiller data
import delimited "C:\Users\chb26\OneDrive\Desktop\EME\Dataset\Cleaned\Shiller_cleaned.csv", clear

* Keep only year and CPI
* Date is in decimal format (e.g., 2019.01), so extract year
gen year = floor(date)
collapse (mean) cpi, by(year)

* Save CPI lookup file
tempfile cpi_data
save `cpi_data', replace

* Get CPI for 2019 (base year)
summ cpi if year == 2019
local cpi_2019 = r(mean)
di as text "CPI 2019 (base year): `cpi_2019'"

restore

/*------------------------------------------------------------------------------
    Merge CPI and perform inflation adjustment
------------------------------------------------------------------------------*/

* Generate year variable from SCF (2019 for this file)
gen year = 2019

* Merge with CPI data
merge m:1 year using `cpi_data', keep(master match) nogen

* Store CPI 2019 value
local cpi_2019 = cpi[1]  // All observations are 2019, so any row works

* Create real (inflation-adjusted) variables in 2019 dollars
* Formula: Real Value = Nominal Value × (CPI_2019 / CPI_Year)
* For 2019 data, the adjustment factor is 1 (no adjustment needed)

gen real_income = income * (`cpi_2019' / cpi)
gen real_networth = networth * (`cpi_2019' / cpi)
gen real_liq = liq * (`cpi_2019' / cpi)
gen real_stocks = stocks * (`cpi_2019' / cpi)
gen real_stock_mutual_funds = stock_mutual_funds * (`cpi_2019' / cpi)

* Label real variables
label variable real_income "Household Income (Real 2019 $)"
label variable real_networth "Net Worth (Real 2019 $)"
label variable real_liq "Liquid Assets (Real 2019 $)"
label variable real_stocks "Stocks (Real 2019 $)"
label variable real_stock_mutual_funds "Stock Mutual Funds (Real 2019 $)"

* Drop temporary variables
drop year cpi

* Quick check of adjustment (for 2019, nominal = real)
summarize income real_income networth real_networth


/*==============================================================================
    Step 4: Construct Dependent Variables
==============================================================================*/

* Total Equity: Direct stocks + Stock Mutual Funds (using real values)
gen real_total_equity = real_stocks + real_stock_mutual_funds
label variable real_total_equity "Total Equity (Real 2019 $)"

* Stock Participation (Binary): 1 if Total Equity > 0, else 0
gen stock_participation = (real_total_equity > 0)
label variable stock_participation "Stock Market Participation (1=Yes)"

* Risky Share (Continuous): Total Equity / Liquid Assets
* Handle edge cases per M&N approach
gen risky_share = .
label variable risky_share "Risky Share (Total Equity / Liquid Assets)"

* Calculate risky share only if liquid assets are positive
replace risky_share = real_total_equity / real_liq if real_liq > 0

* Cap risky share at 1 (100%)
replace risky_share = 1 if risky_share > 1 & risky_share != .

* Flag observations with non-positive liquid assets
gen liq_nonpositive = (real_liq <= 0)
label variable liq_nonpositive "Flag: Non-positive Liquid Assets"

* Summary statistics for new variables
di as text _newline "=== Dependent Variables Summary ==="
summarize real_total_equity stock_participation risky_share

di as text _newline "=== Stock Participation ==="
tab stock_participation

di as text _newline "=== Risky Share Distribution ==="
summarize risky_share, detail

di as text _newline "=== Observations with Non-positive Liquid Assets ==="
tab liq_nonpositive

/*==============================================================================
    Step 5: Construct Control Variables
==============================================================================*/

*------------------------------------------------------------------------------
* Race: Create White dummy
*------------------------------------------------------------------------------
gen race_white = (race == 1)
label variable race_white "White Non-Hispanic (1=Yes)"
label define race_white_lbl 0 "Non-White" 1 "White"
label values race_white race_white_lbl

*------------------------------------------------------------------------------
* Education: Create categorical dummies
*------------------------------------------------------------------------------
gen educ_nohs    = (educ < 12)
gen educ_hs      = (educ == 12)
gen educ_somecol = (educ > 12 & educ < 16)
gen educ_college = (educ >= 16)

label variable educ_nohs    "Education: No High School"
label variable educ_hs      "Education: High School"
label variable educ_somecol "Education: Some College"
label variable educ_college "Education: College+"

* Verification: categories should be mutually exclusive and exhaustive
assert educ_nohs + educ_hs + educ_somecol + educ_college == 1

*------------------------------------------------------------------------------
* Log Income (already inflation-adjusted in Step 3)
*------------------------------------------------------------------------------
gen log_income = ln(real_income + 1)
label variable log_income "Log Real Income"

*------------------------------------------------------------------------------
* Log Liquid Assets (already inflation-adjusted in Step 3)
*------------------------------------------------------------------------------
gen log_liq = ln(real_liq + 1)
label variable log_liq "Log Real Liquid Assets"

*------------------------------------------------------------------------------
* Alternative Risky Share using financial assets denominator (M&N approach)
* Denominator = liq + stocks + stock_mutual_funds
*------------------------------------------------------------------------------
gen real_fin_assets = real_liq + real_total_equity
label variable real_fin_assets "Total Financial Assets (Real 2019 $)"

gen risky_share_fin = .
label variable risky_share_fin "Risky Share (Equity / Financial Assets)"

* Calculate only if denominator is positive
replace risky_share_fin = real_total_equity / real_fin_assets if real_fin_assets > 0

* Cap at 1 (should naturally be ≤ 1 with this denominator, but just in case)
replace risky_share_fin = 1 if risky_share_fin > 1 & risky_share_fin != .

*------------------------------------------------------------------------------
* Summary Statistics for Control Variables
*------------------------------------------------------------------------------
di as text _newline "=== Control Variables Summary ==="

di as text _newline "--- Race ---"
tab race_white

di as text _newline "--- Education Categories ---"
tab1 educ_nohs educ_hs educ_somecol educ_college

di as text _newline "--- Log Income & Log Liquid Assets ---"
summarize log_income log_liq, detail

di as text _newline "--- Risky Share Comparison (LIQ vs FIN denominator) ---"
summarize risky_share risky_share_fin

* Save merged dataset
save "${temp}\scf2019_merged.dta", replace

di as text "2019 SCF merged file saved successfully with inflation adjustment."


/*==============================================================================
    Step 6: Keep Only Required Variables
==============================================================================*/

* Add year identifier
gen year = 2019
label variable year "Survey Year"

* Keep all needed variables in ONE command
keep ///
    yy1 y1 wgt ///                                  /* Identifiers & weights */
    stock_participation risky_share risky_share_fin real_total_equity real_liq /// /* Dependent vars */
    age income networth ///                         /* Nominal controls */
    real_income real_networth ///                   /* Real controls */
    log_income log_liq ///                          /* Log controls */
    educ_nohs educ_hs educ_somecol educ_college /// /* Education dummies */
    race_white ///                                  /* Race */
    risk_tolerance ///                              /* Risk preferences */
    year                                            /* Year identifier */

* Final variable check
describe
summarize

* Save final cleaned dataset
save "${temp}\scf2019_clean.dta", replace

di as text _newline "=== 2019 SCF CLEANING COMPLETE ==="
di as text "Final observations: " _N
di as text "Final variables: " c(k)
di as text "Saved to: ${temp}\scf2019_clean.dta"