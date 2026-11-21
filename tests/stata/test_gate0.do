* Gate 0 as a standing test (plan Gate 0): whatever the settings in config/config.do, the build
* run under the thesis profile must still give thesis Tables 2 and 3 to three decimals.
* Rebuilds data/derived/profiles/thesis/ from the raw files and runs the comparison, then puts the main
* settings back. Run by run_all.do when check_gate0 is 1 (about one minute). Stops with error 9 on a mismatch.
set varabbrev off

use_profile thesis
foreach script in 01_build/01_returns 01_build/02_clean_scf 01_build/03_experience ///
                  02_analysis/01_gate0_participation {
    display _newline "--- thesis profile: `script' ---"
    do "$root/code/`script'.do"
}
use_profile main
display as result "GATE 0 TEST: PASS"
