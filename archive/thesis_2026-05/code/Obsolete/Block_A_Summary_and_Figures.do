/*==============================================================================
    BLOCK A: Summary Statistics & Figure 1 Replication
    
    Produces:
    - Table 1: Summary statistics (Panel A: All, Panel B: Participants)
    - Figure 1: M&N scatter (Old-Young participation diff vs experience diff)
    - Figure 2: Time series of average experienced return
    - Figure 3: Pre/Post 2008 scatter comparison
    
    Requires: scf_final_grid.dta (from 3.2)
==============================================================================*/

clear all
set more off

global cleaned "C:\Users\chb26\OneDrive\Desktop\EME\Dataset\Cleaned"
global output  "C:\Users\chb26\OneDrive\Desktop\EME\Output"

capture mkdir "$output"

use "${cleaned}\scf_final_grid.dta", clear

/*==============================================================================
    STEP 0: KEEP FIRST IMPLICATE
    
    For summary statistics and figures, we use implicate 1 only.
    (Final regression tables in Block B will use all 5 with Rubin's Rules.)
==============================================================================*/

gen implicate = mod(y1, 10)
keep if implicate == 1
drop implicate

di as text "Observations (first implicate): " _N

/*==============================================================================
    STEP 1: PREPARE VARIABLES
==============================================================================*/

* Risk tolerance: reverse so higher = more tolerant (M&N convention)
* SCF codes: 1=substantial risk, 2=above avg, 3=average, 4=no risk
* We want: 1=no risk, 4=substantial risk
gen risk_tol = 5 - risk_tolerance
label var risk_tol "Risk Tolerance (1=Low, 4=High)"

* Additional controls (for later use, but define here for consistency)
gen age_sq    = age^2
gen log_liq_sq = log_liq^2
gen married_d = (married == 1)

/*==============================================================================
    TABLE 1: SUMMARY STATISTICS
    
    Panel A: All households
    Panel B: Stock market participants
    
    Reports: 10th pctile, Median, 90th pctile, Mean, SD
    Following M&N Table I
==============================================================================*/

capture log close
log using "${output}\table1_summary_stats.log", replace text

di as text _newline "============================================================"
di as text "    TABLE 1: SUMMARY STATISTICS (M&N Table I Replication)"
di as text "    Sample: SCF 1989-2019, Household heads aged 25-75"
di as text "============================================================"

*--- PANEL A: ALL HOUSEHOLDS ---

di as text _newline "============================================================"
di as text "    PANEL A: ALL HOUSEHOLDS"
di as text "============================================================"

di as text _newline "--- Age ---"
_pctile age [aw=wgt], p(10 50 90)
di as text "  p10=" %4.0f r(r1) "  p50=" %4.0f r(r2) "  p90=" %4.0f r(r3)
quietly summarize age [aw=wgt]
di as text "  Mean=" %5.1f r(mean) "  SD=" %5.1f r(sd) "  N=" r(N)

di as text _newline "--- Liquid Assets (Real 2019 $) ---"
_pctile real_liq [aw=wgt], p(10 50 90)
di as text "  p10=" %12.0fc r(r1) "  p50=" %12.0fc r(r2) "  p90=" %12.0fc r(r3)
quietly summarize real_liq [aw=wgt]
di as text "  Mean=" %12.0fc r(mean) "  SD=" %12.0fc r(sd)

di as text _newline "--- Total Financial Assets (Real 2019 $) ---"
_pctile real_fin [aw=wgt], p(10 50 90)
di as text "  p10=" %12.0fc r(r1) "  p50=" %12.0fc r(r2) "  p90=" %12.0fc r(r3)
quietly summarize real_fin [aw=wgt]
di as text "  Mean=" %12.0fc r(mean) "  SD=" %12.0fc r(sd)

di as text _newline "--- Income (Real 2019 $) ---"
_pctile real_income [aw=wgt], p(10 50 90)
di as text "  p10=" %12.0fc r(r1) "  p50=" %12.0fc r(r2) "  p90=" %12.0fc r(r3)
quietly summarize real_income [aw=wgt]
di as text "  Mean=" %12.0fc r(mean) "  SD=" %12.0fc r(sd)

di as text _newline "--- Stock Market Participation ---"
quietly summarize stock_participation [aw=wgt]
di as text "  Mean=" %6.3f r(mean) "  (M&N 1960-2007: 0.342)"

di as text _newline "--- Taxable Stock Participation ---"
quietly summarize taxable_participation [aw=wgt]
di as text "  Mean=" %6.3f r(mean)

di as text _newline "--- Retirement Stock Participation ---"
quietly summarize retirement_participation [aw=wgt]
di as text "  Mean=" %6.3f r(mean)

di as text _newline "--- Risk Tolerance (1=Low, 4=High) ---"
_pctile risk_tol [aw=wgt], p(10 50 90)
di as text "  p10=" %3.1f r(r1) "  p50=" %3.1f r(r2) "  p90=" %3.1f r(r3)
quietly summarize risk_tol [aw=wgt]
di as text "  Mean=" %5.3f r(mean) "  SD=" %5.3f r(sd)
di as text "  (M&N full sample mean: 1.826)"

di as text _newline "--- Experienced Stock Return (lambda=1.5) ---"
_pctile experience_1_5 [aw=wgt], p(10 50 90)
di as text "  p10=" %6.4f r(r1) "  p50=" %6.4f r(r2) "  p90=" %6.4f r(r3)
quietly summarize experience_1_5 [aw=wgt]
di as text "  Mean=" %6.4f r(mean) "  SD=" %6.4f r(sd)
di as text "  (M&N p10=0.062, p90=0.119)"

*--- PANEL B: STOCK MARKET PARTICIPANTS ---

di as text _newline "============================================================"
di as text "    PANEL B: STOCK MARKET PARTICIPANTS"
di as text "============================================================"

preserve
keep if stock_participation == 1

di as text _newline "--- N ---"
di as text "  Observations: " _N

di as text _newline "--- Liquid Assets (Real 2019 $) ---"
_pctile real_liq [aw=wgt], p(10 50 90)
di as text "  p10=" %12.0fc r(r1) "  p50=" %12.0fc r(r2) "  p90=" %12.0fc r(r3)
quietly summarize real_liq [aw=wgt]
di as text "  Mean=" %12.0fc r(mean) "  (M&N median: $51,567)"

di as text _newline "--- Income (Real 2019 $) ---"
_pctile real_income [aw=wgt], p(10 50 90)
di as text "  p10=" %12.0fc r(r1) "  p50=" %12.0fc r(r2) "  p90=" %12.0fc r(r3)
quietly summarize real_income [aw=wgt]
di as text "  Mean=" %12.0fc r(mean)

di as text _newline "--- Risky Share (Equity / Total Financial Assets) ---"
_pctile risky_share [aw=wgt], p(10 50 90)
di as text "  p10=" %6.3f r(r1) "  p50=" %6.3f r(r2) "  p90=" %6.3f r(r3)
quietly summarize risky_share [aw=wgt]
di as text "  Mean=" %6.3f r(mean) "  SD=" %6.3f r(sd)
di as text "  (M&N p10=0.071, p90=0.900)"

di as text _newline "--- Risk Tolerance (Participants) ---"
quietly summarize risk_tol [aw=wgt]
di as text "  Mean=" %5.3f r(mean) "  (M&N participants: 2.103)"

di as text _newline "--- Experienced Stock Return (lambda=1.5, Participants) ---"
_pctile experience_1_5 [aw=wgt], p(10 50 90)
di as text "  p10=" %6.4f r(r1) "  p50=" %6.4f r(r2) "  p90=" %6.4f r(r3)
quietly summarize experience_1_5 [aw=wgt]
di as text "  Mean=" %6.4f r(mean) "  SD=" %6.4f r(sd)

restore

*--- PARTICIPATION RATES BY YEAR ---

di as text _newline "============================================================"
di as text "    PARTICIPATION RATES BY YEAR (Weighted)"
di as text "============================================================"

preserve
collapse (mean) stock_participation taxable_participation retirement_participation ///
    risky_share real_income real_liq [aw=wgt], by(year)
    
format stock_participation taxable_participation retirement_participation risky_share %6.3f
format real_income real_liq %12.0fc

list year stock_participation taxable_participation retirement_participation ///
    risky_share real_income real_liq, clean

export delimited using "${output}\table1_by_year.csv", replace
restore

log close

di as text _newline "Table 1 saved to: ${output}\table1_summary_stats.log"

/*==============================================================================
    FIGURE 1: M&N REPLICATION
    
    Scatter plot of:
    X = Difference in experienced returns (Old - Young)
    Y = Difference in stock participation rates (Old - Young)
    
    Each point = one SCF survey year
    Using lambda = 1.5 (ballpark of M&N estimates)
==============================================================================*/

di as text _newline "============================================================"
di as text "    FIGURE 1: M&N SCATTER REPLICATION"
di as text "============================================================"

preserve

* Define age groups
gen age_group = ""
replace age_group = "young" if age <= 40
replace age_group = "old"   if age > 60

keep if age_group != ""

* Collapse to year × age group means
collapse (mean) stock_participation experience_1_5 [aw=wgt], by(year age_group)

* Reshape wide
reshape wide stock_participation experience_1_5, i(year) j(age_group) string

* Differences (Old - Young)
gen part_diff = stock_participationold - stock_participationyoung
gen exp_diff  = experience_1_5old - experience_1_5young

label var part_diff "Participation Diff (Old - Young)"
label var exp_diff  "Experience Diff (Old - Young)"

* Correlation
corr part_diff exp_diff
local corr : di %5.3f r(rho)
di as text "Correlation: `corr'"

* Display data
list year stock_participationyoung stock_participationold part_diff ///
    experience_1_5young experience_1_5old exp_diff, clean

* --- Scatter plot ---
twoway (scatter part_diff exp_diff, ///
        mlabel(year) mlabposition(12) mcolor(blue) msize(medium)) ///
       (lfit part_diff exp_diff, lcolor(red) lpattern(dash) lwidth(medium)), ///
    title("Stock Participation vs. Experienced Returns") ///
    subtitle("Differences between Old (>60) and Young ({&le}40) Households") ///
    ytitle("Difference in Stock Participation (Old - Young)") ///
    xtitle("Difference in Experienced Returns (Old - Young)") ///
    legend(off) ///
    note("Correlation = `corr'. Using {&lambda}=1.5 weighted experience." ///
         "Each point = one SCF survey year (1989-2019).") ///
    ylabel(, format(%4.2f)) xlabel(, format(%5.3f))
graph export "${output}\figure1_mn_scatter.png", replace width(1200)

export delimited using "${output}\figure1_data.csv", replace

restore

/*==============================================================================
    FIGURE 2: AVERAGE EXPERIENCED RETURN OVER TIME
    
    Time series showing how the population-weighted mean experienced
    return evolves. Should peak around 2000 and drop after 2008.
==============================================================================*/

di as text _newline "============================================================"
di as text "    FIGURE 2: EXPERIENCED RETURN TIME SERIES"
di as text "============================================================"

preserve

collapse (mean) experience_1_5 [aw=wgt], by(year)

gen period = "Pre-2008" if year <= 2007
replace period = "Post-2008" if year >= 2010

list year experience_1_5 period, clean

twoway (connected experience_1_5 year if period == "Pre-2008", ///
        lcolor(blue) mcolor(blue) msymbol(circle) lwidth(medium)) ///
       (connected experience_1_5 year if period == "Post-2008", ///
        lcolor(red) mcolor(red) msymbol(square) lwidth(medium)), ///
    title("Average Experienced Stock Return Over Time") ///
    subtitle("Population-weighted mean, {&lambda} = 1.5") ///
    ytitle("Experienced Return") xtitle("Survey Year") ///
    xline(2008, lcolor(gray) lpattern(dash)) ///
    text(0.085 2008.5 "2008 Crisis", size(small) color(gray)) ///
    xlabel(1989(3)2019) ///
    ylabel(, format(%5.3f)) ///
    legend(order(1 "Pre-2008" 2 "Post-2008") rows(1))
graph export "${output}\figure2_experience_timeseries.png", replace width(1200)

export delimited using "${output}\figure2_data.csv", replace

restore

/*==============================================================================
    FIGURE 3: PRE vs POST 2008 SCATTER COMPARISON
    
    Same as Figure 1 but with separate fit lines for pre- and post-crisis.
==============================================================================*/

di as text _newline "============================================================"
di as text "    FIGURE 3: PRE vs POST 2008 SCATTER"
di as text "============================================================"

preserve

gen age_group = ""
replace age_group = "young" if age <= 40
replace age_group = "old"   if age > 60
keep if age_group != ""

collapse (mean) stock_participation experience_1_5 [aw=wgt], by(year age_group)
reshape wide stock_participation experience_1_5, i(year) j(age_group) string

gen part_diff = stock_participationold - stock_participationyoung
gen exp_diff  = experience_1_5old - experience_1_5young

gen period = "Pre-2008" if year <= 2007
replace period = "Post-2008" if year >= 2010

* Correlations by period
corr part_diff exp_diff if period == "Pre-2008"
local corr_pre : di %5.3f r(rho)
corr part_diff exp_diff if period == "Post-2008"
local corr_post : di %5.3f r(rho)

di as text "Pre-2008 correlation:  `corr_pre'"
di as text "Post-2008 correlation: `corr_post'"

twoway (scatter part_diff exp_diff if period == "Pre-2008", ///
        mlabel(year) mlabposition(12) mcolor(blue) msymbol(circle) msize(medium)) ///
       (scatter part_diff exp_diff if period == "Post-2008", ///
        mlabel(year) mlabposition(12) mcolor(red) msymbol(square) msize(medium)) ///
       (lfit part_diff exp_diff if period == "Pre-2008", ///
        lcolor(blue) lpattern(solid) lwidth(medium)) ///
       (lfit part_diff exp_diff if period == "Post-2008", ///
        lcolor(red) lpattern(dash) lwidth(medium)), ///
    title("Experience Effect: Pre vs Post 2008") ///
    subtitle("Differences between Old (>60) and Young ({&le}40) Households") ///
    ytitle("Difference in Stock Participation (Old - Young)") ///
    xtitle("Difference in Experienced Returns (Old - Young)") ///
    legend(order(1 "Pre-2008 ({&rho}=`corr_pre')" ///
                 2 "Post-2008 ({&rho}=`corr_post')") rows(1) size(small)) ///
    note("Blue: 1989-2007 | Red: 2010-2019 | {&lambda}=1.5") ///
    ylabel(, format(%4.2f)) xlabel(, format(%5.3f))
graph export "${output}\figure3_pre_post_scatter.png", replace width(1200)

export delimited using "${output}\figure3_data.csv", replace

restore

/*==============================================================================
    SUMMARY
==============================================================================*/

di as text _newline "============================================================"
di as text "    BLOCK A COMPLETE"
di as text "============================================================"
di as text ""
di as text "Table 1:  ${output}\table1_summary_stats.log"
di as text "          ${output}\table1_by_year.csv"
di as text ""
di as text "Figure 1: ${output}\figure1_mn_scatter.png"
di as text "Figure 2: ${output}\figure2_experience_timeseries.png"
di as text "Figure 3: ${output}\figure3_pre_post_scatter.png"
di as text ""
di as text "============================================================"
