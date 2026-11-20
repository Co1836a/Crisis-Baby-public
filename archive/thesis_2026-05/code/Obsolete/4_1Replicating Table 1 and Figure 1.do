/*==============================================================================
    Replicate Malmendier & Nagel (2011) Table 1 and Figure 1
==============================================================================*/

clear all
set more off

global temp "C:\Users\chb26\OneDrive\Desktop\EME\Dataset\Temp"
global cleaned "C:\Users\chb26\OneDrive\Desktop\EME\Dataset\Cleaned"
global output "C:\Users\chb26\OneDrive\Desktop\EME\Output"

* Create output folder if it doesn't exist
capture mkdir "$output"

* Use scf_with_lags.dta which has the macro data merged
use "${temp}\scf_with_lags.dta", clear

/*==============================================================================
    HANDLE MULTIPLE IMPUTATION
    
    SCF uses multiple imputation with 5 implicates per household (y1 = 1 to 5).
    The implicate number is the LAST DIGIT of y1.
    E.g., y1 = 351 means household 35, implicate 1
          y1 = 352 means household 35, implicate 2
    
    For summary statistics, we use only the first implicate (last digit = 1).
==============================================================================*/

* Extract implicate number (last digit of y1)
gen implicate = mod(y1, 10)

di as text "Implicate distribution:"
tab implicate

* Keep only first implicate
keep if implicate == 1

di as text _newline "Kept only first implicate"
di as text "Observations after filtering: " _N

* Drop the temporary variable
drop implicate

* Verify key variables exist
describe stock_participation risky_share real_income real_liq wgt year
summarize stock_participation risky_share real_income real_liq wgt year

/*==============================================================================
    TABLE 1: Summary Statistics (Replication)
    
    M&N Table 1 shows:
    - Panel A: All households (10th pctile, Median, 90th pctile, Mean, Std Dev)
    - Panel B: Stock market participants
    - Panel C: Bond market participants
    
    Key variables:
    - Liquid assets
    - Income
    - Experienced real stock return (lambda=1.25)
    - Experienced real bond return (lambda=0.75)
    - Stock market participation
    - Bond market participation
    - Elicited risk aversion
    - % Liquid assets in stocks
==============================================================================*/

/*==============================================================================
    TABLE 1 REPLICATION: SUMMARY STATISTICS
    Save results to a log file and CSV
==============================================================================*/

* Close any existing log file first
capture log close

* Start log file to capture all output
log using "${output}\table1_summary_stats.log", replace text

di as text _newline "=============================================="
di as text "    TABLE 1 REPLICATION: SUMMARY STATISTICS"
di as text "=============================================="

*------------------------------------------------------------------------------
* Panel A: All Households
*------------------------------------------------------------------------------
di as text _newline "=== PANEL A: ALL HOUSEHOLDS ==="
di as text "Sample: 1989-2019 (your data)"
di as text ""

* Create a matrix to store results for CSV export
matrix results = J(20, 6, .)
matrix colnames results = p10 p50 p90 mean sd n
local row = 1

* Liquid Assets (real)
di as text "--- Liquid Assets (Real 2019 $) ---"
_pctile real_liq [aw=wgt], p(10 50 90)
local p10 = r(r1)
local p50 = r(r2)
local p90 = r(r3)
quietly summarize real_liq [aw=wgt]
di as text "10th pctile: " %12.0fc `p10'
di as text "Median:      " %12.0fc `p50'
di as text "90th pctile: " %12.0fc `p90'
di as text "Mean:        " %12.0fc r(mean)
di as text "Std Dev:     " %12.0fc r(sd)
matrix results[`row', 1] = `p10'
matrix results[`row', 2] = `p50'
matrix results[`row', 3] = `p90'
matrix results[`row', 4] = r(mean)
matrix results[`row', 5] = r(sd)
matrix results[`row', 6] = r(N)
local ++row

* Income (real)
di as text _newline "--- Income (Real 2019 $) ---"
_pctile real_income [aw=wgt], p(10 50 90)
local p10 = r(r1)
local p50 = r(r2)
local p90 = r(r3)
quietly summarize real_income [aw=wgt]
di as text "10th pctile: " %12.0fc `p10'
di as text "Median:      " %12.0fc `p50'
di as text "90th pctile: " %12.0fc `p90'
di as text "Mean:        " %12.0fc r(mean)
di as text "Std Dev:     " %12.0fc r(sd)
matrix results[`row', 1] = `p10'
matrix results[`row', 2] = `p50'
matrix results[`row', 3] = `p90'
matrix results[`row', 4] = r(mean)
matrix results[`row', 5] = r(sd)
matrix results[`row', 6] = r(N)
local ++row

* Stock Market Participation
di as text _newline "--- Stock Market Participation ---"
quietly summarize stock_participation [aw=wgt]
di as text "Mean:        " %6.3f r(mean)
di as text "(M&N found ~28.5% for 1964-2004)"
matrix results[`row', 4] = r(mean)
matrix results[`row', 5] = r(sd)
matrix results[`row', 6] = r(N)
local ++row

* Risky Share (all households, including zeros)
di as text _newline "--- Risky Share (All Households) ---"
gen risky_share_all = risky_share
replace risky_share_all = 0 if stock_participation == 0
_pctile risky_share_all [aw=wgt], p(10 50 90)
local p10 = r(r1)
local p50 = r(r2)
local p90 = r(r3)
quietly summarize risky_share_all [aw=wgt]
di as text "10th pctile: " %6.3f `p10'
di as text "Median:      " %6.3f `p50'
di as text "90th pctile: " %6.3f `p90'
di as text "Mean:        " %6.3f r(mean)
di as text "Std Dev:     " %6.3f r(sd)
matrix results[`row', 1] = `p10'
matrix results[`row', 2] = `p50'
matrix results[`row', 3] = `p90'
matrix results[`row', 4] = r(mean)
matrix results[`row', 5] = r(sd)
matrix results[`row', 6] = r(N)
local ++row
drop risky_share_all

*------------------------------------------------------------------------------
* Panel B: Stock Market Participants
*------------------------------------------------------------------------------
di as text _newline "=== PANEL B: STOCK MARKET PARTICIPANTS ==="

preserve
keep if stock_participation == 1

* Liquid Assets
di as text _newline "--- Liquid Assets (Real 2019 $) ---"
_pctile real_liq [aw=wgt], p(10 50 90)
local p10 = r(r1)
local p50 = r(r2)
local p90 = r(r3)
quietly summarize real_liq [aw=wgt]
di as text "10th pctile: " %12.0fc `p10'
di as text "Median:      " %12.0fc `p50'
di as text "90th pctile: " %12.0fc `p90'
di as text "Mean:        " %12.0fc r(mean)
di as text "(M&N found median $47,676 for 1964-2004)"
matrix results[`row', 1] = `p10'
matrix results[`row', 2] = `p50'
matrix results[`row', 3] = `p90'
matrix results[`row', 4] = r(mean)
matrix results[`row', 5] = r(sd)
matrix results[`row', 6] = r(N)
local ++row

* Income
di as text _newline "--- Income (Real 2019 $) ---"
_pctile real_income [aw=wgt], p(10 50 90)
local p10 = r(r1)
local p50 = r(r2)
local p90 = r(r3)
quietly summarize real_income [aw=wgt]
di as text "10th pctile: " %12.0fc `p10'
di as text "Median:      " %12.0fc `p50'
di as text "90th pctile: " %12.0fc `p90'
di as text "Mean:        " %12.0fc r(mean)
matrix results[`row', 1] = `p10'
matrix results[`row', 2] = `p50'
matrix results[`row', 3] = `p90'
matrix results[`row', 4] = r(mean)
matrix results[`row', 5] = r(sd)
matrix results[`row', 6] = r(N)
local ++row

* % Liquid Assets in Stocks (Risky Share)
di as text _newline "--- % Liquid Assets in Stocks ---"
_pctile risky_share [aw=wgt], p(10 50 90)
local p10 = r(r1)
local p50 = r(r2)
local p90 = r(r3)
quietly summarize risky_share [aw=wgt]
di as text "10th pctile: " %6.3f `p10'
di as text "Median:      " %6.3f `p50'
di as text "90th pctile: " %6.3f `p90'
di as text "Mean:        " %6.3f r(mean)
di as text "Std Dev:     " %6.3f r(sd)
di as text "(M&N found 10th=5.9%, 90th=90.3%)"
matrix results[`row', 1] = `p10'
matrix results[`row', 2] = `p50'
matrix results[`row', 3] = `p90'
matrix results[`row', 4] = r(mean)
matrix results[`row', 5] = r(sd)
matrix results[`row', 6] = r(N)
local ++row

restore

*------------------------------------------------------------------------------
* Additional Statistics by Year - Save to CSV
*------------------------------------------------------------------------------
di as text _newline "=== PARTICIPATION RATES BY YEAR (Weighted) ==="

* Make sure we're back to the full dataset after Panel B
* (restore was already called above after Panel B)

* Check we have data
di as text "Observations for by-year stats: " _N
if _N == 0 {
    di as error "ERROR: No observations available!"
    error 2000
}

preserve
collapse (mean) stock_participation risky_share real_income real_liq [aw=wgt], by(year)
list, clean
export delimited using "${output}\table1_by_year.csv", replace
restore

* Close log file
log close

di as text _newline "=============================================="
di as text "    TABLE 1 OUTPUT SAVED"
di as text "=============================================="
di as text "Log file: ${output}\table1_summary_stats.log"
di as text "By-year stats: ${output}\table1_by_year.csv"















/*==============================================================================
    Figure 1 Replication - Two Approaches
==============================================================================*/

clear all
set more off

global temp "C:\Users\chb26\OneDrive\Desktop\EME\Dataset\Temp"
global cleaned "C:\Users\chb26\OneDrive\Desktop\EME\Dataset\Cleaned"
global output "C:\Users\chb26\OneDrive\Desktop\EME\Output"

capture mkdir "$output"

use "${cleaned}\scf_final.dta", clear

* Keep only first implicate
gen implicate = mod(y1, 10)
keep if implicate == 1
drop implicate

di as text "Observations: " _N

/*==============================================================================
    APPROACH 1: Your Time Series (Aggregate Experience Over Time)
    
    Shows how average experienced return evolves for the population.
    Useful sanity check: should reflect historical market performance.
==============================================================================*/

preserve

collapse (mean) experience_1_5 [aw=wgt], by(year)

twoway (connected experience_1_5 year, lcolor(blue) mcolor(blue) msymbol(circle)), ///
    title("Average Experienced Stock Return by Year") ///
    subtitle("Population-weighted mean, lambda = 1.5") ///
    ytitle("Experienced Return") xtitle("Survey Year") ///
    ylabel(, format(%4.2f)) ///
    xlabel(1989(3)2019) ///
    note("Should peak around 2000 (after 90s boom) and drop after 2008 crisis.")

graph export "${output}\figure1a_time_series.png", replace

list year experience_1_5, clean

restore

/*==============================================================================
    APPROACH 2: M&N Figure 1 (Experience Gap vs Participation Gap)
    
    Tests the key hypothesis: Do differences in experienced returns between
    old and young households predict differences in stock participation?
    
    - Old: age > 60
    - Young: age <= 40
    - X-axis: Difference in experienced returns (old - young)
    - Y-axis: Difference in stock participation (old - young)
==============================================================================*/

preserve

* Create age groups
gen age_group = .
replace age_group = 1 if age <= 40           // Young
replace age_group = 2 if age > 60 & age < .  // Old

* Keep only young and old
keep if age_group != .

* Collapse to get means by year and age group
collapse (mean) stock_participation experience_1_5 [aw=wgt], by(year age_group)

* Reshape to wide format
reshape wide stock_participation experience_1_5, i(year) j(age_group)

* Calculate differences (old - young)
* age_group 1 = young, age_group 2 = old
gen part_diff = stock_participation2 - stock_participation1
gen exp_diff = experience_1_52 - experience_1_51

* Label for display
label variable part_diff "Participation Difference (Old - Young)"
label variable exp_diff "Experience Difference (Old - Young)"

* Display the data
di as text ""
di as text "=============================================="
di as text "     M&N FIGURE 1 DATA"
di as text "=============================================="
di as text ""
di as text "Year | Part_Young | Part_Old | Part_Diff | Exp_Young | Exp_Old | Exp_Diff"
di as text "----------------------------------------------------------------------"
list year stock_participation1 stock_participation2 part_diff ///
         experience_1_51 experience_1_52 exp_diff, clean noobs

* Calculate correlation
correlate part_diff exp_diff
local corr : di %5.3f r(rho)

* Create the scatter plot (M&N Figure 1)
twoway (scatter part_diff exp_diff, mlabel(year) mlabposition(12) mcolor(blue)) ///
       (lfit part_diff exp_diff, lcolor(red) lpattern(dash)), ///
    title("Figure 1: Stock Participation vs. Experienced Returns") ///
    subtitle("Differences between Old (>60) and Young (≤40) Households") ///
    ytitle("Difference in Stock Participation") ///
    xtitle("Difference in Experienced Returns") ///
    legend(off) ///
    note("Correlation = `corr'. Positive correlation supports M&N hypothesis." ///
         "Each point is one SCF survey year (1989-2019).")

graph export "${output}\figure1b_mn_scatter.png", replace

* Save data
export delimited using "${output}\figure1_data.csv", replace

restore

/*==============================================================================
    Summary
==============================================================================*/

di as text ""
di as text "=============================================="
di as text "           FIGURES SAVED"
di as text "=============================================="
di as text "Time series:  ${output}\figure1a_time_series.png"
di as text "M&N scatter:  ${output}\figure1b_mn_scatter.png"
di as text "Data:         ${output}\figure1_data.csv"
di as text "=============================================="