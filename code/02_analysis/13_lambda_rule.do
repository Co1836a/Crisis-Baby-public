* Step 1.3: one rule for lambda, on the grid from -1 to 5.
* For each outcome (participation, taxable, retirement) and sample (pooled, before 2008, after 2008) the
* probit is estimated at the lambda chosen by the rule in force (lambda_choice; under lambda_rule = sum5 the
* grid point with the highest log-likelihood summed over the five implicates, found by the grid search in
* code/02_analysis/10_lambda_search.py), at the grid points just below and just above it, and at the thesis
* lambda. Stata checks that the chosen lambda is at least a local maximum of the five-implicate
* log-likelihood: the full search is the Python loop, this is its check.
* In:  $derived/scf_analysis.dta (with wgt_norm); output/tables/lambda_choice.csv
* Out: output/tables/lambda_rule.csv   outcome, sample, item (chosen, below, above, thesis), lambda,
*        b, se (Rubin's rules, robust standard errors), ll_imp1, ll_mean5 (weights averaging one), n_imp1
* Python twin and check: code/02_analysis/13_lambda_rule.py (python, compare, table).
set varabbrev off

capture program drop post_lambda
program define post_lambda, rclass
    args results outcome sample item lambda depvar cond
    tempname B V LL N R b se llmean
    lambda_index `lambda'
    local A "`r(A)'"
    fit5 `depvar', regressors(`A') controls($controls_part) cond(`cond') wvar(wgt_norm)
    matrix `B'  = r(B)
    matrix `V'  = r(V)
    matrix `LL' = r(ll)
    matrix `N'  = r(N)
    matrix `R'  = (1)
    rubin_contrast `B' `V' `R'
    scalar `b'  = r(b)
    scalar `se' = r(se)
    mata: st_numscalar("`llmean'", mean(st_matrix("`LL'")))
    post `results' ("`outcome'") ("`sample'") ("`item'") (`lambda') (`b') (`se') (`LL'[1, 1]) (`llmean') (`N'[1, 1])
    display as text %-14s "`outcome'" %-8s "`sample'" %-8s "`item'" " lambda " %5.1f `lambda' ///
        "  beta " %8.3f `b' " (" %6.3f `se' ")  log-likelihood, mean of five " %12.3f `llmean'
    return scalar llmean = `llmean'
end

use_analysis
confirm variable wgt_norm

local pooled "1"
local pre    "year < $post_start"
local post   "year >= $post_start"
local dep_participation "stock_participation"
local dep_taxable       "taxable_participation"
local dep_retirement    "retirement_participation"

tempname results
postfile `results' str14 outcome str8 sample str8 item double(lambda b se ll_imp1 ll_mean5 n_imp1) ///
    using "$derived/lambda_rule.dta", replace

foreach o in participation taxable retirement {
    foreach s in pooled pre post {
        lambda_choice `o' `s'
        local lam = r(lambda)
        post_lambda `results' `o' `s' chosen `lam' `dep_`o'' "``s''"
        local ll_best = r(llmean)

        * The neighbours on the grid (none beyond the edge of the grid)
        foreach side in below above {
            local sign = cond("`side'" == "below", -1, 1)
            local near = round(`lam' + `sign'*$lambda_step, 1e-6)
            capture lambda_index `near'
            if _rc continue
            post_lambda `results' `o' `s' `side' `near' `dep_`o'' "``s''"
            if r(llmean) > `ll_best' + 1e-6 {
                display as error "`o', `s': lambda `near' has a higher log-likelihood than the chosen lambda `lam'"
                exit 9
            }
        }

        * The thesis lambda, for the row above in the bridge
        if "`o'" == "participation" local thesis "${thesis_lambda_`s'}"
        else                         local thesis "$thesis_lambda_account"
        post_lambda `results' `o' `s' thesis `thesis' `dep_`o'' "``s''"
    }
}
postclose `results'

use "$derived/lambda_rule.dta", clear
export delimited using "$root/output/tables/lambda_rule.csv", replace
display as result "Step 1.3: every chosen lambda is a local maximum; written to output/tables/lambda_rule.csv"
