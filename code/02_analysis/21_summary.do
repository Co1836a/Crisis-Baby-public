* Descriptive exhibits: thesis Table 1 on the corrected data and the series behind Figures 1, 2 and 7.
* No regression. Every statistic is computed on each implicate with the SCF weights and averaged over the five
* implicates. The experienced return is taken at the lambda the pooled participation probit chooses.
*   stats    mean, standard deviation and 10th, 50th and 90th percentiles, for all households and for
*            stock-market participants; indicators have a mean only
*   wave     by survey wave: the three participation rates, the mean experienced return, and both for old heads
*            (older than old_above), young heads (young_upto or younger) and their difference
*   corr     across waves, the correlation of the old-minus-young difference in experienced returns with that
*            in participation: all waves, and the waves before and after 2008
*   returns  the real stock return of calendar year crisis_year
*   lambda   the lambda of the experienced return above
* Income and liquid assets are winsorised at the 1st and 99th percentiles within wave by the build
* (02_clean_scf.do); dollars are those of the extract (extract_vintage).
* In:  $derived/scf_analysis.dta; $derived/returns_annual.dta; output/tables/lambda_choice.csv
* Out: output/tables/summary.csv   table, sample, variable, stat, value, n (rows on implicate 1; waves for corr)
* Python twin and check: code/02_analysis/21_summary.py (python, compare, table).
set varabbrev off

use_analysis
confirm variable wgt_norm risktol real_liq real_fin real_income risky_share
lambda_choice participation pooled
local lam = r(lambda)
lambda_index `lam'
gen double experience = `r(A)'

tempname results mean sd p10 p50 p90 old young D r k
postfile `results' str8 table str12 sample str24 variable str16 stat double(value n) ///
    using "$derived/summary.dta", replace
post `results' ("lambda") ("pooled") ("experience") ("lambda") (`lam') (.)

* --- stats: all households and participants
local cond_all          "1"
local cond_participants "stock_participation == 1"
local indicators "stock_participation taxable_participation retirement_participation"
foreach s in all participants {
    quietly count if implicate == 1 & (`cond_`s'')
    local n = r(N)
    foreach v in age real_liq real_fin real_income risktol experience risky_share `indicators' {
        foreach x in mean sd p10 p50 p90 {
            scalar ``x'' = 0
        }
        forvalues m = 1/5 {
            quietly summarize `v' if implicate == `m' & (`cond_`s'') [aw=wgt_norm]
            scalar `mean' = `mean' + r(mean)/5
            scalar `sd'   = `sd'   + r(sd)/5
            _pctile `v' if implicate == `m' & (`cond_`s'') [pw=wgt_norm], p(10 50 90)
            scalar `p10' = `p10' + r(r1)/5
            scalar `p50' = `p50' + r(r2)/5
            scalar `p90' = `p90' + r(r3)/5
        }
        post `results' ("stats") ("`s'") ("`v'") ("mean") (`mean') (`n')
        local is_indicator : list v in indicators
        if !`is_indicator' {
            foreach x in sd p10 p50 p90 {
                post `results' ("stats") ("`s'") ("`v'") ("`x'") (``x'') (`n')
            }
        }
        display as text %-14s "`s'" %-26s "`v'" " mean " %12.4f `mean' "  p10 " %12.4f `p10' "  p90 " %12.4f `p90'
    }
}

* --- wave: participation rates, mean experienced return, old against young
local nw : word count $waves
matrix `D' = J(`nw', 3, .)
local i = 0
foreach y of global waves {
    local ++i
    quietly count if implicate == 1 & year == `y'
    local n = r(N)
    foreach v in `indicators' experience {
        scalar `mean' = 0
        forvalues m = 1/5 {
            quietly summarize `v' if implicate == `m' & year == `y' [aw=wgt_norm]
            scalar `mean' = `mean' + r(mean)/5
        }
        post `results' ("wave") ("`y'") ("`v'") ("mean") (`mean') (`n')
    }
    local j = 0
    foreach v in experience stock_participation {
        local ++j
        scalar `old'   = 0
        scalar `young' = 0
        forvalues m = 1/5 {
            quietly summarize `v' if implicate == `m' & year == `y' & age > $old_above [aw=wgt_norm]
            scalar `old' = `old' + r(mean)/5
            quietly summarize `v' if implicate == `m' & year == `y' & age <= $young_upto [aw=wgt_norm]
            scalar `young' = `young' + r(mean)/5
        }
        post `results' ("wave") ("`y'") ("`v'") ("mean_old")        (`old')            (`n')
        post `results' ("wave") ("`y'") ("`v'") ("mean_young")      (`young')          (`n')
        post `results' ("wave") ("`y'") ("`v'") ("old_minus_young") (`old' - `young')  (`n')
        matrix `D'[`i', `j'] = `old' - `young'
    }
    matrix `D'[`i', 3] = `y'
}

* --- corr: the two old-minus-young differences across waves
local sel_pooled ":> 0"
local sel_pre    ":< $post_start"
local sel_post   ":>= $post_start"
foreach s in pooled pre post {
    mata: st_numscalar("`r'", correlation(select(st_matrix("`D'")[., (1, 2)], st_matrix("`D'")[., 3] `sel_`s''))[2, 1])
    mata: st_numscalar("`k'", sum(st_matrix("`D'")[., 3] `sel_`s''))
    post `results' ("corr") ("`s'") ("old_minus_young") ("corr") (`r') (`k')
    display as text "correlation across waves, `s': " %6.3f `r' " (" `k' " waves)"
}

* --- returns: the row labelled y holds the return from January of y-1 to January of y, calendar year y-1
use year real_return using "$derived/returns_annual.dta", clear
quietly summarize real_return if year == $crisis_year + 1, meanonly
assert r(N) == 1
post `results' ("returns") ("$crisis_year") ("real_return") ("value") (r(mean)) (.)
postclose `results'

use "$derived/summary.dta", clear
export delimited using "$root/output/tables/summary.csv", replace
display as result "Summary statistics: written to output/tables/summary.csv"
