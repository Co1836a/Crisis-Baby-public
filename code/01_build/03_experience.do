* Experienced returns A(age, wave; lambda) on the lambda grid, merged onto the household file.
*   A = sum_{k=1}^{age-1} (age-k)^lambda * R[wave-k+shift] / sum_{k=1}^{age-1} (age-k)^lambda
*   shift = 0 (thesis timing) or 1 (calendar timing); R[y] is the row labelled y in returns_annual.dta.
* In:  data/derived/returns_annual.dta, data/derived/scf_households.dta
* Out: data/derived/experience_lookup.dta   year x age, columns A_j, Apos_j, Aneg_j with lambda = min + j*step,
*                                            for $waves and the holdout waves $holdout_waves (ages and years only)
*      data/derived/scf_analysis.dta

if      "$return_timing" == "thesis"   local shift = 0
else if "$return_timing" == "calendar" local shift = 1
else {
    display as error "return_timing must be thesis or calendar"
    exit 198
}

capture mata: mata drop experience_table()
mata:
real matrix experience_table(real matrix R, real rowvector waves, real scalar amin, real scalar amax,
                             real colvector lam, real scalar shift)
{
    real scalar    t, a, j, row, nl
    real colvector k, w, idx
    real matrix    x, out

    nl  = rows(lam)
    out = J(cols(waves)*(amax - amin + 1), 2 + 3*nl, .)
    row = 0
    for (t = 1; t <= cols(waves); t++) {
        for (a = amin; a <= amax; a++) {
            row++
            k   = (1::(a - 1))
            idx = (waves[t] :- k :+ shift) :- R[1, 1] :+ 1
            if (min(idx) < 1 | max(idx) > rows(R)) _error("return series too short for wave " + strofreal(waves[t]))
            x = R[idx, 2..4]
            if (hasmissing(x)) _error("missing return inside a history")
            out[row, 1] = waves[t]
            out[row, 2] = a
            for (j = 1; j <= nl; j++) {
                w = (a :- k):^lam[j]
                out[row, 2 + j]        = quadcross(w, x[., 1])/quadsum(w)
                out[row, 2 + nl + j]   = quadcross(w, x[., 2])/quadsum(w)
                out[row, 2 + 2*nl + j] = quadcross(w, x[., 3])/quadsum(w)
            }
        }
    }
    return(out)
}
end

use "$root/data/derived/returns_annual.dta", clear
drop if missing(real_return)
assert year == year[_n-1] + 1 if _n > 1

local names "year age"
foreach stub in A Apos Aneg {
    forvalues j = 0/`=$lambda_n - 1' {
        local names "`names' `stub'_`j'"
    }
}
mata: R    = st_data(., ("year", "real_return", "ret_pos", "ret_neg"))
mata: lam  = $lambda_min :+ $lambda_step :* (0::($lambda_n - 1))
local open_waves "$waves"
local sealed_waves "$holdout_waves"
local lookup_waves : list open_waves | sealed_waves
mata: out  = experience_table(R, strtoreal(tokens(st_local("lookup_waves"))), $age_min, $age_max, lam, `shift')
clear
mata: st_addobs(rows(out))
mata: st_store(., st_addvar("double", tokens(st_local("names"))), out)
recast int year age
label data "Experienced returns; lambda_j = $lambda_min + j*$lambda_step; timing: $return_timing"
isid year age
save "$root/data/derived/experience_lookup.dta", replace

use "$root/data/derived/scf_households.dta", clear
merge m:1 year age using "$root/data/derived/experience_lookup.dta", keep(master match)
assert _merge == 3
drop _merge
sort year y1
save "$root/data/derived/scf_analysis.dta", replace
