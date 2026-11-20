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
global output  "C:\Users\chb26\OneDrive\Desktop\EME\Output\Modified"

capture mkdir "$output"
capture log close
log using "${output}\block_a.log", replace text
use "${cleaned}\scf_final_grid.dta", clear


/*==============================================================================
    STEP 0: KEEP FIRST IMPLICATE
==============================================================================*/

capture drop implicate
gen implicate = mod(y1, 10)
keep if implicate == 1
drop implicate

di as text "Observations (first implicate): " _N

/*==============================================================================
    GRAPH SCHEME: QJE-style academic formatting
    
    - White background, minimal gridlines
    - Serif-adjacent fonts (Stata default maps well to print)
    - Restrained colour palette: navy, cranberry
    - No boxes around legends or plots
    - Thin axes, substantive labels
==============================================================================*/

set scheme s2mono
graph set window fontface "Times New Roman"

/*==============================================================================
    STEP 1: PREPARE VARIABLES
==============================================================================*/

gen risk_tol = 5 - risk_tolerance
label var risk_tol "Risk Tolerance (1=Low, 4=High)"

gen age_sq    = age^2
gen log_liq_sq = log_liq^2
gen married_d = (married == 1)

/*==============================================================================
    TABLE 1: SUMMARY STATISTICS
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


* --- Add to Block A, in the Panel A summary statistics section ---

di as text _newline "--- Internet Use for Investing ---"
di as text "  (Available from 1998 onward only)"

* Overall rate (1998+ observations only)
quietly summarize iinternet if iinternet != . [aw=wgt]
di as text "  Overall (1998+): mean = " %5.3f r(mean) "  N = " r(N)

* By year
di as text ""
di as text "  Year   Internet Use Rate   N"
di as text "  --------------------------------"
forvalues y = 1998(3)2019 {
    * Not all years are multiples of 3 starting from 1998
    * SCF years from 1998: 1998, 2001, 2004, 2007, 2010, 2013, 2016, 2019
    capture quietly summarize iinternet if year == `y' & iinternet != . [aw=wgt]
    if _rc == 0 & r(N) > 0 {
        di as text "  `y'     " %5.1f = r(mean)*100 "%              " r(N)
    }
}

* By participation status
di as text ""
di as text "  Internet use by participation status (1998+):"
quietly summarize iinternet if stock_participation == 1 & iinternet != . [aw=wgt]
di as text "    Participants:     " %5.1f = r(mean)*100 "%"
quietly summarize iinternet if stock_participation == 0 & iinternet != . [aw=wgt]
di as text "    Non-participants: " %5.1f = r(mean)*100 "%"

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
    FIGURE 1: M&N REPLICATION SCATTER
    
    QJE style: clean white background, single fitted line, year labels,
    minimal decoration, informative note.
==============================================================================*/

di as text _newline "============================================================"
di as text "    FIGURE 1: M&N SCATTER REPLICATION"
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

label var part_diff "Participation Diff (Old - Young)"
label var exp_diff  "Experience Diff (Old - Young)"

corr part_diff exp_diff
local corr : di %5.3f r(rho)
di as text "Correlation: `corr'"

list year stock_participationyoung stock_participationold part_diff ///
    experience_1_5young experience_1_5old exp_diff, clean

twoway (scatter part_diff exp_diff, ///
        mlabel(year) mlabsize(vsmall) mlabposition(12) mlabcolor(navy) ///
        mcolor(navy) msymbol(circle) msize(medlarge)) ///
       (lfit part_diff exp_diff, ///
        lcolor(cranberry) lpattern(dash) lwidth(medthin)), ///
    title("") ///
    ytitle("Difference in stock participation (old {&minus} young)", ///
        size(medsmall)) ///
    xtitle("Difference in experienced returns (old {&minus} young)", ///
        size(medsmall)) ///
    ylabel(, angle(horizontal) format(%4.2f) labsize(small) ///
        grid glcolor(gs14) glpattern(solid)) ///
    xlabel(, format(%5.3f) labsize(small) ///
        grid glcolor(gs14) glpattern(solid)) ///
    legend(off) ///
    graphregion(color(white) margin(small)) ///
    plotregion(color(white) margin(medsmall))
graph export "${output}\figure1_mn_scatter.png", replace width(1800)

/*    note("Notes: Each point represents one SCF survey year (1989{&ndash}2019)." ///
         "Experienced returns use {&lambda} = 1.5 weighted average of real S&P 500 returns since birth." ///
         "Old: household head age > 60. Young: household head age {&le} 40. Correlation = `corr'.", ///
         size(vsmall) color(gs6)) ///   */
		 
export delimited using "${output}\figure1_data.csv", replace

restore

/*==============================================================================
    FIGURE 2: AVERAGE EXPERIENCED RETURN OVER TIME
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
        lcolor(navy) mcolor(navy) msymbol(circle) ///
        lwidth(medthin) msize(medsmall)) ///
       (connected experience_1_5 year if period == "Post-2008", ///
        lcolor(cranberry) mcolor(cranberry) msymbol(square) ///
        lwidth(medthin) msize(medsmall)), ///
    title("") ///
    ytitle("Experienced return", size(medsmall)) ///
    xtitle("Survey year", size(medsmall)) ///
    xline(2008, lcolor(gs10) lpattern(dash) lwidth(thin)) ///
    text(0.085 2008.5 "2008 Crisis", size(vsmall) color(gs8)) ///
    xlabel(1989 1992 1995 1998 2001 2004 2007 2010 2013 2016 2019, ///
        labsize(vsmall) angle(45)) ///
    ylabel(0.050(0.010)0.120, format(%5.3f) labsize(small) ///
        angle(horizontal) grid glcolor(gs14) glpattern(solid)) ///
    legend(order(1 "Pre-2008" 2 "Post-2008") ///
        rows(1) size(small) region(lcolor(white)) ///
        ring(0) position(2)) ///
    graphregion(color(white) margin(small)) ///
    plotregion(color(white) margin(medsmall))
graph export "${output}\figure2_experience_timeseries.png", replace width(1800)

   /* note("Notes: Population-weighted mean of experienced stock return, {&lambda} = 1.5." ///
         "Source: SCF 1989{&ndash}2019. Shiller S&P 500 real total return index.", /// 
         size(vsmall) color(gs6)) /// */
		 
export delimited using "${output}\figure2_data.csv", replace

restore

/*==============================================================================
    FIGURE 3: PRE vs POST 2008 SCATTER COMPARISON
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

corr part_diff exp_diff if period == "Pre-2008"
local corr_pre : di %5.3f r(rho)
corr part_diff exp_diff if period == "Post-2008"
local corr_post : di %5.3f r(rho)

di as text "Pre-2008 correlation:  `corr_pre'"
di as text "Post-2008 correlation: `corr_post'"

twoway (scatter part_diff exp_diff if period == "Pre-2008", ///
        mlabel(year) mlabsize(vsmall) mlabposition(12) mlabcolor(navy) ///
        mcolor(navy) msymbol(circle) msize(medlarge)) ///
       (scatter part_diff exp_diff if period == "Post-2008", ///
        mlabel(year) mlabsize(vsmall) mlabposition(12) mlabcolor(cranberry) ///
        mcolor(cranberry) msymbol(square) msize(medlarge)) ///
       (lfit part_diff exp_diff if period == "Pre-2008", ///
        lcolor(navy) lpattern(solid) lwidth(medthin)) ///
       (lfit part_diff exp_diff if period == "Post-2008", ///
        lcolor(cranberry) lpattern(dash) lwidth(medthin)), ///
    title("") ///
    ytitle("Difference in stock participation (old {&minus} young)", ///
        size(medsmall)) ///
    xtitle("Difference in experienced returns (old {&minus} young)", ///
        size(medsmall)) ///
    ylabel(, angle(horizontal) format(%4.2f) labsize(small) ///
        grid glcolor(gs14) glpattern(solid)) ///
    xlabel(, format(%5.3f) labsize(small) ///
        grid glcolor(gs14) glpattern(solid)) ///
    legend(order(1 "Pre-2008 ({&rho} = `corr_pre')" ///
                 2 "Post-2008 ({&rho} = `corr_post')") ///
        rows(1) size(small) region(lcolor(white)) ///
        ring(0) position(5)) ///
    graphregion(color(white) margin(small)) ///
    plotregion(color(white) margin(medsmall))
graph export "${output}\figure3_pre_post_scatter.png", replace width(1800)

  /*  note("Notes: Each point represents one SCF survey year. Blue: 1989{&ndash}2007; Red: 2010{&ndash}2019." ///
         "Experienced returns use {&lambda} = 1.5 weighted average. Old: age > 60; Young: age {&le} 40.", /// 
         size(vsmall) color(gs6))    */
		 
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

log close
