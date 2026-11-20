/*==============================================================================
    Convert Variable Names to Lowercase
    Run this for any dataset you want to check/convert
==============================================================================*/

clear all
set more off

* ===== CHANGE THESE =====
local year = 1989
local yy = "89"
local raw_folder = "1989"
* ========================

global raw "C:\Users\chb26\OneDrive\Desktop\EME\Dataset\Raw\SCF\\`raw_folder'"

/*------------------------------------------------------------------------------
    Convert and overwrite if needed
------------------------------------------------------------------------------*/

* Uncomment below to actually convert and save:


use "${raw}\p`yy'i6.dta", clear
rename *, lower
save "${raw}\p`yy'i6.dta", replace
di as text "p`yy'i6.dta converted to lowercase and saved."


/*------------------------------------------------------------------------------
    Check Summary Extract file (rscfp####.dta)
------------------------------------------------------------------------------*/
di as text _newline "=== Checking rscfp`year'.dta ==="

use "${raw}\rscfp`year'.dta" in 1/10, clear
describe, short

/*------------------------------------------------------------------------------
    Convert and overwrite if needed
------------------------------------------------------------------------------*/

* Uncomment below to actually convert and save:


use "${raw}\rscfp`year'.dta", clear
rename *, lower
save "${raw}\rscfp`year'.dta", replace
di as text "rscfp`year'.dta converted to lowercase and saved."
