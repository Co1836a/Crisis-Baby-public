/* -------------------------------------------------------------------------
   SCRIPT: Clean_SCF_2019_FULL.do
   PURPOSE: Extract Risk/Mutual Funds, Merge with Summary, and Clean Variables
   AUTHOR: [Your Name]
   DATE: 2026-01-19
   ------------------------------------------------------------------------- */

clear all
set more off

* ----------------------------------------------------------------------
* 1. SETUP DIRECTORIES
* ----------------------------------------------------------------------
* RAW DATA location (Where p19i6.dta and rscfp2019.dta live)
global raw_dir "C:\Users\chb26\OneDrive\Desktop\EME\Dataset\Stata\SCF\"

* CLEANED DATA location (Where the output goes)
capture mkdir "C:\Users\chb26\OneDrive\Desktop\EME\Dataset\Stata\Cleaned"
global out_dir "C:\Users\chb26\OneDrive\Desktop\EME\Dataset\Stata\Cleaned"

* ----------------------------------------------------------------------
* 2. EXTRACT MISSING VARIABLES FROM FULL PUBLIC DATA
* ----------------------------------------------------------------------
* We need to get Risk Tolerance and Mutual Funds from the big file.
* CRITICAL FIX: We extract 'y1' (Implicate ID) to ensure unique merging.

local full_filename "p19i6.dta"

display "Extracting variables from `full_filename'..."

* Load only the 4 variables we need:
* yy1   = Household ID
* y1    = Implicate ID (1-5) -> REQUIRED FOR MERGE
* x3014 = Risk Tolerance
* x3822 = Stock Mutual Funds
use yy1 y1 x3014 x3822 using "$raw_dir\`full_filename'", clear

* Rename for clarity
rename x3014 risk_tolerance
rename x3822 stock_mutual_funds

* Label them
label var risk_tolerance "Risk Tolerance (1=High, 4=No Risk)"
label var stock_mutual_funds "Stock Mutual Funds (Full Data)"

* Save this small extract to the CLEANED folder
save "$out_dir\extract_2019.dta", replace

* ----------------------------------------------------------------------
* 3. MERGE WITH SUMMARY EXTRACT
* ----------------------------------------------------------------------
display "Loading Summary Extract..."
use "$raw_dir\rscfp2019.dta", clear

display "Merging..."
* CRITICAL FIX: Merge on BOTH Household ID (yy1) and Implicate ID (y1)
merge 1:1 yy1 y1 using "$out_dir\extract_2019.dta"

* Check the merge (Should be _merge==3 for all rows)
tab _merge
keep if _merge == 3
drop _merge

* ----------------------------------------------------------------------
* 4. VARIABLE CONSTRUCTION (DEPENDENT VARS)
* ----------------------------------------------------------------------

* A. Total Equity (Direct Stocks + Mutual Funds)
* The Summary 'stocks' variable often excludes the funds found in 'x3822'.
* Replace missing dots with 0 to allow addition.
replace stocks = 0 if stocks == .
replace stock_mutual_funds = 0 if stock_mutual_funds == .

gen total_equity = stocks + stock_mutual_funds
label var total_equity "Total Equity (Direct + Funds)"

* B. Stock Market Participation (Binary)
gen stock_part = (total_equity > 0)
label var stock_part "Stock Participant (1=Yes)"

* C. Risky Asset Share
* Share = Total Equity / Liquid Assets
gen risky_share = total_equity / liq
replace risky_share = . if liq <= 0  // Undefined if no liquid assets
replace risky_share = 1 if risky_share > 1 & risky_share != . // Cap at 100% (rare data errors)
label var risky_share "Risky Share of Liquid Assets"

* ----------------------------------------------------------------------
* 5. VARIABLE CONSTRUCTION (CONTROLS)
* ----------------------------------------------------------------------
* Renaming standard variables to be consistent across years

gen age_sq = age^2
label var age_sq "Age Squared"

* Education Dummies (SCF: educ is years. 0-11=NoHS, 12=HS, 13-15=SomeCol, 16+=Col)
gen edu_cat = 1
replace edu_cat = 2 if educ >= 12
replace edu_cat = 3 if educ >= 13
replace edu_cat = 4 if educ >= 16
label define edu_lbl 1 "No High School" 2 "High School" 3 "Some College" 4 "College Degree"
label values edu_cat edu_lbl

* Race Dummies (SCF: race is categorical)
* Usually 1=White, 2=Black, 3=Hispanic/Latino, 4/5=Other
gen race_white = (race == 1)
gen race_black = (race == 2)
gen race_hisp  = (race == 3)

* Log Income (Handle zeros)
gen log_income = log(income + 1)
label var log_income "Log Household Income"

* Log Net Worth (Handle negatives/zeros using inverse hyperbolic sine or simple shift)
* Simple shift for now:
gen log_networth = log(networth + 1)
replace log_networth = 0 if networth <= 0

* ----------------------------------------------------------------------
* 6. SAVE FINAL DATASET
* ----------------------------------------------------------------------
save "$out_dir\scf_2019_merged_clean.dta", replace

display "SUCCESS! File saved to: $out_dir\scf_2019_merged_clean.dta"