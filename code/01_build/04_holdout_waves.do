* 2022 and 2025 waves: the whitelist is built now; everything else stays sealed until Phase 4.
set varabbrev off
* In:  data/raw/scf/$holdout_vintage/rscfpYYYY.dta, YYYY in $holdout_waves   (whitelisted variables only)
*      data/raw/scf/full/pYYi6.dta                                         (sealed part only)
* Out: data/derived/holdout_open.dta    one row per household x implicate, heads aged $age_min-$age_max:
*                                       identifiers, weight, age, education, race, marital status, children,
*                                       and the controls built from them. No sample rule: the positive-liquid-
*                                       asset rule needs a sealed variable.
*      data/sealed/holdout_sealed.dta   written only when holdout_open = 1: every other variable the pipeline
*                                       uses, X3014, X3822, the employer-plan questions (X4135-X4138,
*                                       X4735-X4738) and the sample flag. Nothing is displayed.
* The sealed part is a program, holdout_sealed_part, so that tests/stata/test_seal.do can rehearse it on 2019.
* Experienced returns for these waves are in data/derived/experience_lookup.dta (03_experience.do).

capture program drop holdout_sealed_part
program define holdout_sealed_part
    * holdout_sealed_part "<waves>" "<vintage>" "<output file>"
    args waves vintage outfile
    holdout_check_waves `waves'
    tempfile pooled full
    local first = 1
    foreach y of local waves {
        local yy = substr("`y'", 3, 2)
        quietly {
            use yy1 y1 x3014 x3822 x4135 x4136 x4137 x4138 x4735 x4736 x4737 x4738 ///
                using "$root/data/raw/scf/full/p`yy'i6.dta", clear
            save `full', replace
            use yy1 y1 lf occat1 income networth liq fin equity stocks stmutf reteq thrift irakh dbplant ///
                internet iinternet using "$root/data/raw/scf/`vintage'/rscfp`y'.dta", clear
            merge 1:1 yy1 y1 using `full', assert(match) nogenerate
            gen int year = `y'
            gen byte in_sample = liq > 0 if !missing(liq)
            if `first' == 0 append using `pooled'
            save `pooled', replace
        }
        local first = 0
    }
    quietly {
        sort year y1
        label data "SEALED holdout variables, vintage `vintage'; open only with holdout_open = 1"
        save "`outfile'", replace
    }
    display as text "Sealed part written: `outfile'"
end

* --- open part: whitelist only
tempfile open
local first = 1
foreach y of global holdout_waves {
    use $holdout_whitelist using "$root/data/raw/scf/$holdout_vintage/rscfp`y'.dta", clear
    gen int year = `y'
    keep if inrange(age, $age_min, $age_max)
    if `first' == 0 append using `open'
    save `open', replace
    local first = 0
}
gen byte implicate = mod(y1, 10)
gen byte race_white = race == 1
gen byte married_d  = married == 1
gen int  kids_sq    = kids^2
gen byte educ_hs_thesis         = educ == 12
gen byte educ_somecol_thesis    = educ == 13
gen byte educ_college_thesis    = educ == 14
gen byte educ_hs_corrected      = edcl == 2
gen byte educ_somecol_corrected = edcl == 3
gen byte educ_college_corrected = edcl == 4
sort year y1
isid year y1
label data "2022/2025 whitelist, heads aged $age_min-$age_max, no sample rule; vintage $holdout_vintage"
compress
save "$derived/holdout_open.dta", replace
tabulate year implicate

* --- sealed part: only in Phase 4
if "$holdout_open" == "1" {
    holdout_sealed_part "$holdout_waves" "$holdout_vintage" "$root/data/sealed/holdout_sealed.dta"
}
else {
    display as text "holdout_open = 0: sealed part not built; no 2022/2025 variable outside the whitelist was read."
}
