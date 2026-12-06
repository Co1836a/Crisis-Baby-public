* Runs the Stata part of the project from raw data to tables.
* Usage, from Stata:   cd "<project folder>"   then
*     do run_all.do           builds the data under the settings in config/config.do (data/derived/), then runs
*                             the tests: lambda by value, Gate 0 (the thesis profile still reproduces thesis
*                             Tables 2 and 3) and the holdout seal. Log: output/logs/run_all.log
*     do run_all.do bridge    the same, and then the bridge table: rebuilds and re-estimates every step in
*                             bridge_run (config/config.do). Log of that part: output/logs/run_bridge.log
*     do run_all.do tables    the same, and then the tables of Phase 1 (code/02_analysis/11 to 18), of
*                             Phase 2 (19, 20) and the summary statistics (21). Log of that part:
*                             output/logs/run_tables.log
*     do run_all.do only <script> [<script> ...]
*                             only the named scripts of code/02_analysis (e.g. 17_replicate_se 18_bootstrap), on
*                             the data of the last build: no rebuild, no tests. Log: output/logs/run_only.log
* Or double-click run_stata.bat / run_stata_bridge.bat / run_stata_tables.bat.
gettoken mode scripts : 0
if "`mode'" == "" local mode "main"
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
foreach lib in rubin holdout lambda profiles estimate scf {
    do "$root/code/lib/`lib'.do"
}

if !inlist("`mode'", "main", "bridge", "tables", "only") {
    display as error "run_all.do takes no argument, or the word bridge, tables or only"
    exit 198
}

* Only some scripts, on the data as last built (no rebuild, no tests)
if "`mode'" == "only" {
    if "`scripts'" == "" {
        display as error "do run_all.do only <script> [<script> ...]: name the scripts of code/02_analysis"
        exit 198
    }
    capture log close _all
    log using "$root/output/logs/run_only.log", replace text name(master)
    display "Started $S_DATE $S_TIME | Stata `c(stata_version)' `c(edition_real)' | lambda rule: $lambda_rule | scripts: `scripts'"
    display "No rebuild: the data are those of the last run of run_all.do."
    use_profile main
    foreach script of local scripts {
        display _newline "=== 02_analysis/`script' ==="
        do "$root/code/02_analysis/`script'.do"
    }
    display "Finished $S_DATE $S_TIME"
    log close master
    exit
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
display _newline "=== tests/stata/test_rubin ==="
do "$root/tests/stata/test_rubin.do"
display _newline "=== tests/stata/test_scf_use ==="
do "$root/tests/stata/test_scf_use.do"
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

* Bridge table: only on request, and only after the build and the tests above have passed.
if "`mode'" == "bridge" {
    log using "$root/output/logs/run_bridge.log", replace text name(master)
    display "Started $S_DATE $S_TIME | Stata `c(stata_version)' `c(edition_real)' | bridge steps: $bridge_run"
    do "$root/code/02_analysis/02_bridge.do"
    display "Finished $S_DATE $S_TIME"
    log close master
}

* Phase 1 and Phase 2 tables: only on request, and only after the build and the tests above have passed.
if "`mode'" == "tables" {
    log using "$root/output/logs/run_tables.log", replace text name(master)
    display "Started $S_DATE $S_TIME | Stata `c(stata_version)' `c(edition_real)' | lambda rule: $lambda_rule"
    timer clear
    local step = 0
    foreach script in 11_tests 12_likelihoods 13_lambda_rule 14_pension_control 15_risky_share 16_probit_scale ///
                      17_replicate_se 18_bootstrap 19_age_profiles 20_strength 21_summary {
        local ++step
        display _newline "=== 02_analysis/`script' ==="
        timer on `step'
        do "$root/code/02_analysis/`script'.do"
        timer off `step'
    }
    timer list
    display "Finished $S_DATE $S_TIME"
    log close master
}
