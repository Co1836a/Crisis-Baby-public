* Seal test (plan Step 0.8 and Section 10.5): while holdout_open is off, nothing sealed can be loaded,
* the sealed build refuses the 2022 and 2025 waves, and the open file holds only whitelisted variables.
* Also rehearses the sealed part of the build on 2019, an open wave. Run by run_all.do.
set varabbrev off
local saved_open "$holdout_open"
global holdout_open 0

* 1. Loading a sealed file fails
capture noisily use_sealed "$root/data/sealed/holdout_sealed.dta", clear
assert _rc == 459

* 2. The sealed build refuses each holdout wave, before reading anything
foreach y of global holdout_waves {
    capture noisily holdout_sealed_part "`y'" "$holdout_vintage" "`c(tmpdir)'/never_written.dta"
    assert _rc == 459
}

* 3. While the seal has never been opened, data/sealed/ holds no file
if "`saved_open'" != "1" {
    local sealed_files : dir "$root/data/sealed" files "*.dta"
    assert `"`sealed_files'"' == ""
}

* 4. The open file: whitelisted and derived variables only, holdout waves only, ages in range
use "$derived/holdout_open.dta", clear
unab present : _all
local allowed $holdout_whitelist year implicate race_white married_d kids_sq            ///
              educ_hs_thesis educ_somecol_thesis educ_college_thesis                     ///
              educ_hs_corrected educ_somecol_corrected educ_college_corrected
local extra : list present - allowed
assert `"`extra'"' == ""
levelsof year, local(years)
local holdout "$holdout_waves"
assert `: list years === holdout'
assert inrange(age, $age_min, $age_max)
assert inrange(implicate, 1, 5)

* 5. Rehearsal on 2019: the sealed part runs, and its sample flag gives the household file's 2019 sample
tempfile rehearsal ages
holdout_sealed_part "2019" "$holdout_vintage" "`rehearsal'"
use yy1 y1 age using "$root/data/raw/scf/$holdout_vintage/rscfp2019.dta", clear
save `ages'
use "`rehearsal'", clear
confirm variable lf occat1 income networth liq fin equity stocks stmutf reteq thrift irakh dbplant ///
                 internet iinternet x3014 x3822 x4135 x4136 x4137 x4138 x4735 x4736 x4737 x4738 in_sample year
merge 1:1 yy1 y1 using `ages', assert(match) nogenerate
quietly count if in_sample == 1 & inrange(age, $age_min, $age_max)
local n_rehearsal = r(N)
use year using "$derived/scf_households.dta", clear
quietly count if year == 2019
assert r(N) == `n_rehearsal'

global holdout_open `saved_open'
display as result "SEAL TEST: PASS"
