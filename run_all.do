* Runs the Stata part of the project from raw data to tables.
* Usage, from Stata:   cd "<project folder>"   then   do run_all.do
version 19
clear all
set more off
set varabbrev off

global root "`c(pwd)'"
capture confirm file "$root/config/config.do"
if _rc {
    display as error "Run this from the project folder: cd there first, then do run_all.do"
    exit 601
}
do "$root/config/config.do"
do "$root/code/lib/rubin.do"
do "$root/code/lib/holdout.do"

capture log close _all
log using "$root/output/logs/run_all.log", replace text name(master)
display "Started $S_DATE $S_TIME | Stata `c(stata_version)' `c(edition_real)'"
display "Settings: vintage=$extract_vintage educ=$educ_coding deflation=$deflation timing=$return_timing"

timer clear
local step = 0
foreach script in 01_build/01_returns 01_build/02_clean_scf 01_build/03_experience 01_build/04_holdout_waves ///
               02_analysis/01_gate0_participation {
    local ++step
    display _newline "=== `script' ==="
    timer on `step'
    do "$root/code/`script'.do"
    timer off `step'
}
display _newline "=== tests/stata/test_seal ==="
do "$root/tests/stata/test_seal.do"
timer list
display "Finished $S_DATE $S_TIME"
log close master
