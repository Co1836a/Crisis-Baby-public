* Runs the Stata part of the project from raw data to tables.
* Usage, from Stata:   cd "<project folder>"   then   do run_all.do
* Builds the data under the settings in config/config.do (data/derived/), then runs the tests:
* Gate 0 (the thesis profile still reproduces thesis Tables 2 and 3) and the holdout seal.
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
foreach lib in rubin holdout lambda profiles {
    do "$root/code/lib/`lib'.do"
}

capture log close _all
log using "$root/output/logs/run_all.log", replace text name(master)
display "Started $S_DATE $S_TIME | Stata `c(stata_version)' `c(edition_real)'"
use_profile main

timer clear
local step = 0
foreach script in 01_build/01_returns 01_build/02_clean_scf 01_build/03_experience 01_build/04_holdout_waves {
    local ++step
    display _newline "=== `script' ==="
    timer on `step'
    do "$root/code/`script'.do"
    timer off `step'
}

* Tests
display _newline "=== tests/stata/test_lambda ==="
do "$root/tests/stata/test_lambda.do"
if "$check_gate0" == "1" {
    local ++step
    display _newline "=== tests/stata/test_gate0 ==="
    timer on `step'
    do "$root/tests/stata/test_gate0.do"
    timer off `step'
}
else display _newline "check_gate0 is off: the Gate 0 test was skipped."
display _newline "=== tests/stata/test_seal ==="
do "$root/tests/stata/test_seal.do"
timer list
display "Finished $S_DATE $S_TIME"
log close master
