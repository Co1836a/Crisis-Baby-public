/* -------------------------------------------------------------------------
   PROJECT: Depression Babies Replication
   FILE:    08_figure1_replication.do
   PURPOSE: Replicate M&N Figure 1 and create extensions
   ------------------------------------------------------------------------- */

clear all
set more off

global cleaned "C:\Users\chb26\OneDrive\Desktop\EME\Dataset\Cleaned"
global output "C:\Users\chb26\OneDrive\Desktop\EME\Output"

capture mkdir "$output"

use "${cleaned}\scf_final_grid.dta", clear

* Keep first implicate only
gen implicate = mod(y1, 10)
keep if implicate == 1
drop implicate

di as text "Observations: " _N

/* =========================================================================
   FIGURE 1: M&N REPLICATION
   
   X-axis: Difference in experienced returns (Old - Young)
   Y-axis: Difference in stock participation (Old - Young)
   
   Using Lambda = 2 weighted experience (your optimal lambda)
   - Old: age > 60
   - Young: age <= 40
   ========================================================================= */

di as text _newline "=========================================================="
di as text "     FIGURE 1: M&N REPLICATION (Lambda = 2)"
di as text "=========================================================="

* Use lambda = 2 experience (your optimal)
gen exp_weighted = experience_2

* Create age groups
capture drop age_group
gen age_group = ""
replace age_group = "young" if age <= 40
replace age_group = "old" if age > 60

* Keep only young and old for this analysis
preserve
keep if age_group != ""

* Collapse to get means by year and age group
collapse (mean) stock_participation exp_weighted [aw=wgt], by(year age_group)

* Reshape to wide format
reshape wide stock_participation exp_weighted, i(year) j(age_group) string

* Calculate differences (Old - Young)
gen part_diff = stock_participationold - stock_participationyoung
gen exp_diff = exp_weightedold - exp_weightedyoung

* Label variables
label var part_diff "Participation Difference (Old - Young)"
label var exp_diff "Experience Difference (Old - Young)"

* Display data
di as text _newline "--- Figure 1 Data ---"
list year stock_participationyoung stock_participationold part_diff exp_weightedyoung exp_weightedold exp_diff, clean

* Calculate correlation
corr part_diff exp_diff
local corr : di %5.3f r(rho)

* Create Figure 1: M&N Style Scatter Plot with Fit Line
twoway (scatter part_diff exp_diff, mlabel(year) mlabposition(12) mcolor(blue) msize(medium)) ///
       (lfit part_diff exp_diff, lcolor(red) lpattern(dash) lwidth(medium)), ///
    title("Figure 1: Stock Participation vs. Experienced Returns") ///
    subtitle("Differences between Old (>60) and Young (≤40) Households") ///
    ytitle("Difference in Stock Participation (Old - Young)") ///
    xtitle("Difference in Experienced Returns (Old - Young)") ///
    legend(off) ///
    note("Correlation = `corr'. Using λ=2 weighted experience." ///
         "Each point represents one SCF survey year (1989-2019).") ///
    ylabel(, format(%4.2f)) xlabel(, format(%4.3f))
graph export "${output}\figure1_mn_replication.png", replace

* Save data for reference
save "${output}\figure1_data.dta", replace
export delimited using "${output}\figure1_data.csv", replace

restore

/* =========================================================================
   FIGURE 2: FIGURE 1 WITH PRE/POST 2008 SPLIT
   
   Same as Figure 1, but with:
   - Blue points & line: Pre-2008 (1989-2007)
   - Red points & line: Post-2008 (2010-2019)
   ========================================================================= */

di as text _newline "=========================================================="
di as text "     FIGURE 2: PRE vs POST 2008 COMPARISON"
di as text "=========================================================="

preserve
keep if age_group != ""

* Collapse to get means by year and age group (using lambda=2)
collapse (mean) stock_participation exp_weighted [aw=wgt], by(year age_group)

* Reshape to wide format
reshape wide stock_participation exp_weighted, i(year) j(age_group) string

* Calculate differences
gen part_diff = stock_participationold - stock_participationyoung
gen exp_diff = exp_weightedold - exp_weightedyoung

* Create period indicator
gen period = "Pre-2008" if year <= 2007
replace period = "Post-2008" if year >= 2010

* Display data by period
di as text _newline "--- Pre-2008 Data ---"
list year part_diff exp_diff if period == "Pre-2008", clean

di as text _newline "--- Post-2008 Data ---"
list year part_diff exp_diff if period == "Post-2008", clean

* Calculate correlations by period
corr part_diff exp_diff if period == "Pre-2008"
local corr_pre : di %5.3f r(rho)

corr part_diff exp_diff if period == "Post-2008"
local corr_post : di %5.3f r(rho)

di as text _newline "Correlation Pre-2008: `corr_pre'"
di as text "Correlation Post-2008: `corr_post'"

* Create Figure 2: Split by Period
twoway (scatter part_diff exp_diff if period == "Pre-2008", mlabel(year) mlabposition(12) mcolor(blue) msymbol(circle) msize(medium)) ///
       (scatter part_diff exp_diff if period == "Post-2008", mlabel(year) mlabposition(12) mcolor(red) msymbol(square) msize(medium)) ///
       (lfit part_diff exp_diff if period == "Pre-2008", lcolor(blue) lpattern(solid) lwidth(medium)) ///
       (lfit part_diff exp_diff if period == "Post-2008", lcolor(red) lpattern(dash) lwidth(medium)), ///
    title("Figure 2: Experience Effect Pre vs Post 2008") ///
    subtitle("Did the relationship change after the financial crisis?") ///
    ytitle("Difference in Stock Participation (Old - Young)") ///
    xtitle("Difference in Experienced Returns (Old - Young)") ///
    legend(order(1 "Pre-2008 (ρ=`corr_pre')" 2 "Post-2008 (ρ=`corr_post')" 3 "Pre-2008 Fit" 4 "Post-2008 Fit") rows(2) size(small)) ///
    note("Blue: 1989-2007 | Red: 2010-2019 | Using λ=2 weighted experience") ///
    ylabel(, format(%4.2f)) xlabel(, format(%4.3f))
graph export "${output}\figure2_pre_post_2008.png", replace

* Save data
export delimited using "${output}\figure2_data.csv", replace

restore

/* =========================================================================
   FIGURE 3: AVERAGE EXPERIENCED RETURN BY YEAR (Lambda = 2)
   
   Time series showing how average experienced return evolves
   ========================================================================= */

di as text _newline "=========================================================="
di as text "     FIGURE 3: AVERAGE EXPERIENCED RETURN BY YEAR (λ=2)"
di as text "=========================================================="

preserve

* Collapse to year level using lambda = 2 experience
collapse (mean) experience_2 [aw=wgt], by(year)

* Label
label var experience_2 "Average Experienced Return (λ=2)"

* Display data
di as text _newline "--- Average Experienced Return by Year ---"
list year experience_2, clean

* Create period variable for coloring
gen period = "Pre-2008" if year <= 2007
replace period = "Post-2008" if year >= 2010

* Create Figure 3: Time Series
twoway (connected experience_2 year if period == "Pre-2008", lcolor(blue) mcolor(blue) msymbol(circle) lwidth(medium)) ///
       (connected experience_2 year if period == "Post-2008", lcolor(red) mcolor(red) msymbol(square) lwidth(medium)), ///
    title("Figure 3: Average Experienced Stock Return Over Time") ///
    subtitle("Population-weighted mean, λ = 2") ///
    ytitle("Experienced Return") xtitle("Survey Year") ///
    xline(2008, lcolor(gray) lpattern(dash)) ///
    text(0.09 2008.5 "2008 Crisis", size(small) color(gray)) ///
    xlabel(1989(3)2019) ///
    ylabel(, format(%4.3f)) ///
    legend(order(1 "Pre-2008" 2 "Post-2008") rows(1)) ///
    note("Should peak around 2000 (after 90s boom) and reflect 2008 crash impact")
graph export "${output}\figure3_experience_time_series.png", replace

* Save data
export delimited using "${output}\figure3_data.csv", replace

restore

/* =========================================================================
   SUMMARY
   ========================================================================= */

di as text _newline "=========================================================="
di as text "                    FIGURES SAVED"
di as text "=========================================================="
di as text ""
di as text "Figure 1: M&N Replication (Old vs Young, Simple Avg)"
di as text "  → ${output}\figure1_mn_replication.png"
di as text "  → ${output}\figure1_data.csv"
di as text ""
di as text "Figure 2: Pre vs Post 2008 Split"
di as text "  → ${output}\figure2_pre_post_2008.png"
di as text "  → ${output}\figure2_data.csv"
di as text ""
di as text "Figure 3: Experienced Return Time Series (λ=2)"
di as text "  → ${output}\figure3_experience_time_series.png"
di as text "  → ${output}\figure3_data.csv"
di as text ""
di as text "=========================================================="