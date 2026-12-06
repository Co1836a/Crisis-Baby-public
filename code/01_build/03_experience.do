* Experienced returns A(age, wave; lambda) on the lambda grid, merged onto the household file.
*   A = sum_{k=1}^{age-1} (age-k)^lambda * R[wave-k+shift] / sum_{k=1}^{age-1} (age-k)^lambda
*   R[y] is the return of calendar year y (the row labelled y in returns_annual.dta). shift = 0 is calendar
*   timing, the formula of the paper: the most recent year of a wave-t history is t-1. shift = -1 is the thesis
*   timing, kept for Gate 0 and the bridge: the most recent year is t-2.
* In:  data/derived/returns_annual.dta, data/derived/scf_households.dta
* Out: data/derived/experience_lookup.dta   year x age, columns A_j, Apos_j, Aneg_j with lambda = min + j*step,
*                                            for $waves and the holdout waves $holdout_waves (ages and years only)
*      data/derived/experience_forms.dta    year x age, other summaries of the same histories:
*                                            seg<S>_<s>  plain average return in piece s (1 = earliest) of S equal
*                                                        pieces, S in $segment_specs (thesis Table 9)
*                                            exp_j, hyp_j  A under exponential weights exp(-rho k) and hyperbolic
*                                                        weights 1/(1 + h k), k = years before the survey, with
*                                                        parameter <form>_min + j*<form>_step (thesis Table 10)
*      data/derived/scf_analysis.dta        the household file with experience_lookup.dta merged on
set varabbrev off

if      "$return_timing" == "thesis"   local shift = -1
else if "$return_timing" == "calendar" local shift = 0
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

* segment_table: the history of age a in wave t has a-1 returns. It is cut into S consecutive pieces of
* floor((a-1)/S) years; the years left over go one each to the most recent pieces (as in the thesis).
capture mata: mata drop segment_table()
mata:
real matrix segment_table(real matrix R, real rowvector waves, real scalar amin, real scalar amax,
                          real rowvector specs, real scalar shift)
{
    real scalar    t, a, i, s, S, row, c, n, base, extra, len, start
    real colvector k, idx, x
    real matrix    out

    out = J(cols(waves)*(amax - amin + 1), 2 + sum(specs), .)
    row = 0
    for (t = 1; t <= cols(waves); t++) {
        for (a = amin; a <= amax; a++) {
            row++
            n   = a - 1
            k   = (n::1)
            idx = (waves[t] :- k :+ shift) :- R[1, 1] :+ 1
            if (min(idx) < 1 | max(idx) > rows(R)) _error("return series too short for wave " + strofreal(waves[t]))
            x = R[idx, 2]
            if (hasmissing(x)) _error("missing return inside a history")
            out[row, 1] = waves[t]
            out[row, 2] = a
            c = 2
            for (i = 1; i <= cols(specs); i++) {
                S     = specs[i]
                base  = floor(n/S)
                extra = n - base*S
                start = 1
                for (s = 1; s <= S; s++) {
                    len = base + (s > S - extra)
                    c++
                    out[row, c] = mean(x[|start \ start + len - 1|])
                    start = start + len
                }
            }
        }
    }
    return(out)
}
end

* altform_table: A under the exponential and the hyperbolic form, one column per grid value of the parameter.
capture mata: mata drop altform_table()
mata:
real matrix altform_table(real matrix R, real rowvector waves, real scalar amin, real scalar amax,
                          real colvector rho, real colvector h, real scalar shift)
{
    real scalar    t, a, j, row
    real colvector k, idx, x, w
    real matrix    out

    out = J(cols(waves)*(amax - amin + 1), 2 + rows(rho) + rows(h), .)
    row = 0
    for (t = 1; t <= cols(waves); t++) {
        for (a = amin; a <= amax; a++) {
            row++
            k   = (1::(a - 1))
            idx = (waves[t] :- k :+ shift) :- R[1, 1] :+ 1
            if (min(idx) < 1 | max(idx) > rows(R)) _error("return series too short for wave " + strofreal(waves[t]))
            x = R[idx, 2]
            if (hasmissing(x)) _error("missing return inside a history")
            out[row, 1] = waves[t]
            out[row, 2] = a
            for (j = 1; j <= rows(rho); j++) {
                w = exp(-rho[j] :* k)
                out[row, 2 + j] = quadcross(w, x)/quadsum(w)
            }
            for (j = 1; j <= rows(h); j++) {
                w = 1 :/ (1 :+ h[j] :* k)
                out[row, 2 + rows(rho) + j] = quadcross(w, x)/quadsum(w)
            }
        }
    }
    return(out)
}
end

use "$derived/returns_annual.dta", clear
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
save "$derived/experience_lookup.dta", replace

* Other summaries of the same histories (R and the list of waves are still in memory)
local specs "$segment_specs"
local names "year age"
foreach S of local specs {
    forvalues s = 1/`S' {
        local names "`names' seg`S'_`s'"
    }
}
forvalues j = 0/`=$exp_n - 1' {
    local names "`names' exp_`j'"
}
forvalues j = 0/`=$hyp_n - 1' {
    local names "`names' hyp_`j'"
}
mata: out = segment_table(R, strtoreal(tokens(st_local("lookup_waves"))), $age_min, $age_max, strtoreal(tokens(st_local("specs"))), `shift')
mata: alt = altform_table(R, strtoreal(tokens(st_local("lookup_waves"))), $age_min, $age_max, $exp_min :+ $exp_step :* (0::($exp_n - 1)), $hyp_min :+ $hyp_step :* (0::($hyp_n - 1)), `shift')
mata: assert(out[., (1, 2)] == alt[., (1, 2)])
mata: out = (out, alt[|1, 3 \ ., .|])
clear
mata: st_addobs(rows(out))
mata: st_store(., st_addvar("double", tokens(st_local("names"))), out)
recast int year age
label data "Step-function averages and alternative weighting forms; timing: $return_timing"
isid year age
save "$derived/experience_forms.dta", replace

use "$derived/scf_households.dta", clear
merge m:1 year age using "$derived/experience_lookup.dta", keep(master match)
assert _merge == 3
drop _merge
sort year y1
save "$derived/scf_analysis.dta", replace
