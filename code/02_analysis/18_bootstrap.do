* Step 1.4: the bootstrap that redoes the lambda search in every draw, Stata part.
* The draws are the Python loop (code/02_analysis/18_bootstrap.py, started with run_bootstrap.bat). This script
*   (1) checks the weighting of a draw: in draw 1, the participation probit at the lambda the full sample
*       chooses, on each implicate of each sample, with weights wgt_norm x the household's count in the draw
*       (households drawn zero times left out), against the same fits in Python (18_bootstrap.py check);
*   (2) once the draws of this specification are done (output/tables/bootstrap_draws.csv; its column tag must
*       be that of check_counts.csv), summarises them: standard deviations,
*       percentiles (the definition of summarize, detail and _pctile), the lambda chosen, and the difference
*       between the periods.
* In:  $derived/scf_analysis.dta; data/derived/bootstrap/check_counts.csv; output/tables/lambda_choice.csv,
*      bootstrap_draws.csv
* Out: output/tables/bootstrap.csv   sample, stat, value
* Python twin and check: code/02_analysis/18_bootstrap.py (check, python, compare, table).
set varabbrev off

tempfile counts
import delimited using "$root/data/derived/bootstrap/check_counts.csv", clear varnames(1)
local tag = tag[1]
keep year yy1 count
save `counts'

use_analysis
merge m:1 year yy1 using `counts', keep(master match)
assert _merge == 3
drop _merge
gen double wcount = wgt_norm*count

tempname results
postfile `results' str16 sample str32 stat double value using "$derived/bootstrap_summary.dta", replace
local pooled "1"
local pre    "year < $post_start"
local post   "year >= $post_start"
foreach s in pooled pre post {
    lambda_choice participation `s'
    local lam = r(lambda)
    lambda_index `lam'
    local A "`r(A)'"
    forvalues m = 1/5 {
        quietly probit stock_participation `A' $controls_part if implicate == `m' & (``s'') & count > 0 [pw=wcount]
        post `results' ("`s'") ("draw1_imp`m'") (_b[`A'])
    }
    display as text "draw 1, `s': done"
}

local same = 0
capture confirm file "$root/output/tables/bootstrap_draws.csv"
if _rc == 0 {
    import delimited using "$root/output/tables/bootstrap_draws.csv", clear varnames(1) asdouble
    local same = tag[1] == "`tag'"
    if !`same' display as text "output/tables/bootstrap_draws.csv is from another specification (`=tag[1]'; now `tag'): not summarised"
}
if `same' {
    foreach s in pooled pre post {
        quietly count if sample == "`s'"
        post `results' ("`s'") ("draws") (r(N))
        foreach f in beta_full beta_chosen beta_common {
            quietly summarize `f' if sample == "`s'"
            post `results' ("`s'") ("`f'_sd") (r(sd))
            _pctile `f' if sample == "`s'", p(2.5 97.5)
            post `results' ("`s'") ("`f'_p2.5") (r(r1))
            post `results' ("`s'") ("`f'_p97.5") (r(r2))
        }
        foreach f in lam_sum5 lam_imp1 {
            _pctile `f' if sample == "`s'", p(2.5 50 97.5)
            post `results' ("`s'") ("`f'_p2.5") (r(r1))
            post `results' ("`s'") ("`f'_p50") (r(r2))
            post `results' ("`s'") ("`f'_p97.5") (r(r3))
        }
        quietly count if sample == "`s'"
        local n = r(N)
        quietly count if sample == "`s'" & lam_sum5 < -1e-9
        post `results' ("`s'") ("share_lambda_below_0") (r(N)/`n')
        quietly summarize at_edge if sample == "`s'"
        post `results' ("`s'") ("share_at_edge") (r(mean))
    }
    keep if inlist(sample, "pre", "post")
    keep draw sample beta_common beta_chosen
    reshape wide beta_common beta_chosen, i(draw) j(sample) string
    foreach f in beta_common beta_chosen {
        gen double d_`f' = `f'post - `f'pre
        quietly summarize d_`f'
        post `results' ("post_minus_pre") ("`f'_sd") (r(sd))
        local n = r(N)
        _pctile d_`f', p(2.5 97.5)
        post `results' ("post_minus_pre") ("`f'_p2.5") (r(r1))
        post `results' ("post_minus_pre") ("`f'_p97.5") (r(r2))
        quietly count if d_`f' < 0 & !missing(d_`f')
        post `results' ("post_minus_pre") ("`f'_share_below_0") (r(N)/`n')
    }
}
else display as text "No bootstrap draws of this specification yet: only the check of draw 1 is written"
postclose `results'

use "$derived/bootstrap_summary.dta", clear
export delimited using "$root/output/tables/bootstrap.csv", replace
display as result "Step 1.4: written to output/tables/bootstrap.csv"
