* Step 1.7: could a change in the probit's scale explain a fall in the coefficient after 2008?
* A probit fixes the error variance at one, so its coefficients are the latent coefficients divided by the
* error standard deviation of the sample. If unobserved differences between households grew after 2008,
* every post-2008 coefficient shrinks without any change in behaviour (Allison 1999; Williams 2009).
* Four checks on the participation probit of the main specification:
*   ame            average marginal effect of the experienced return, before and after 2008 (margins)
*   ratio_college  its coefficient over the coefficient on a college degree: the scale cancels (nlcom)
*   lpm            its coefficient in a linear probability model
*   hetprobit      one pooled model: the experienced return, its interaction with the post-2008 period, and
*                  an error standard deviation of exp(omega x post-2008)
* The first three compare the two subsamples at one common lambda (the pooled choice; item common), since
* coefficients at different lambdas are in different units, and at each sample's own lambda (item own).
* Table controls: the coefficients on the main controls before and after 2008, at the common lambda.
* Every number is computed on each implicate and combined with Rubin's rules (mean; within-implicate
* variance plus 1.2 times the between-implicate variance); a difference between the two periods is formed
* within each implicate first, with the two variances added (independent samples).
* In:  $derived/scf_analysis.dta (with wgt_norm); output/tables/lambda_choice.csv
* Out: output/tables/probit_scale.csv   table (probit, controls, hetprobit), sample (pre, post, diff, pooled),
*        item (common, own), stat, lambda, est, se. The stats ll_probit and ll_het are log-likelihoods
*        (mean of five implicates, weights averaging one; no standard error)
* Python twin and check: code/02_analysis/16_probit_scale.py (python, compare, table).
set varabbrev off

use_analysis
confirm variable wgt_norm

local pre  "year < $post_start"
local post "year >= $post_start"
pension_controls
local shown "educ_hs educ_somecol educ_college married_d race_white retired self_employed `r(vars)'"

tempname results M est
tempfile longfile diffs
postfile `results' str12 table str8 sample str8 item str16 stat double(lambda est v) byte m using "`longfile'", replace

* --- the two subsamples
foreach item in common own {
    foreach s in pre post {
        if "`item'" == "common" lambda_choice participation pooled
        else                    lambda_choice participation `s'
        local lam = r(lambda)
        lambda_index `lam'
        local A "`r(A)'"
        forvalues m = 1/5 {
            quietly probit stock_participation `A' $controls_part if implicate == `m' & (``s'') ///
                [pw=wgt_norm], vce(robust)
            post `results' ("probit") ("`s'") ("`item'") ("b") (`lam') (_b[`A']) (_se[`A']^2) (`m')
            if "`item'" == "common" {
                foreach v of local shown {
                    post `results' ("controls") ("`s'") ("`item'") ("`v'") (`lam') (_b[`v']) (_se[`v']^2) (`m')
                }
            }
            quietly nlcom _b[`A']/_b[educ_college]
            matrix `M' = r(b)
            scalar `est' = `M'[1, 1]
            matrix `M' = r(V)
            post `results' ("probit") ("`s'") ("`item'") ("ratio_college") (`lam') (`est') (`M'[1, 1]) (`m')
            quietly margins, dydx(`A')
            matrix `M' = r(b)
            scalar `est' = `M'[1, 1]
            matrix `M' = r(V)
            post `results' ("probit") ("`s'") ("`item'") ("ame") (`lam') (`est') (`M'[1, 1]) (`m')
            quietly regress stock_participation `A' $controls_part if implicate == `m' & (``s'') ///
                [pw=wgt_norm], vce(robust)
            post `results' ("probit") ("`s'") ("`item'") ("lpm") (`lam') (_b[`A']) (_se[`A']^2) (`m')
        }
        display as text "`item' lambda, `s': done"
    }
}

* --- one pooled model with a scale for the post-2008 period
gen byte post2008 = year >= $post_start
lambda_choice participation pooled
local lam = r(lambda)
lambda_index `lam'
local A "`r(A)'"
gen double A_post2008 = `A'*post2008
tempname b V
forvalues m = 1/5 {
    quietly probit stock_participation `A' A_post2008 $controls_part if implicate == `m' [pw=wgt_norm], vce(robust)
    post `results' ("hetprobit") ("pooled") ("common") ("b_probit") (`lam') (_b[`A']) (_se[`A']^2) (`m')
    post `results' ("hetprobit") ("pooled") ("common") ("d_probit") (`lam') (_b[A_post2008]) (_se[A_post2008]^2) (`m')
    post `results' ("hetprobit") ("pooled") ("common") ("ll_probit") (`lam') (e(ll)) (.) (`m')
    capture hetprobit stock_participation `A' A_post2008 $controls_part if implicate == `m' [pw=wgt_norm], ///
        het(post2008) vce(robust) iterate(100)
    local rc = _rc
    local ok = 0
    if `rc' == 0 local ok = (e(converged) == 1)
    if `ok' {
        * e(b): the main equation in the order given (the two experience terms first), then the one
        * coefficient of the scale equation, last
        matrix `b' = e(b)
        matrix `V' = e(V)
        local K = colsof(`b')
        post `results' ("hetprobit") ("pooled") ("common") ("b_het") (`lam') (`b'[1, 1]) (`V'[1, 1]) (`m')
        post `results' ("hetprobit") ("pooled") ("common") ("d_het") (`lam') (`b'[1, 2]) (`V'[2, 2]) (`m')
        post `results' ("hetprobit") ("pooled") ("common") ("lnsigma") (`lam') (`b'[1, `K']) (`V'[`K', `K']) (`m')
        post `results' ("hetprobit") ("pooled") ("common") ("ll_het") (`lam') (e(ll)) (.) (`m')
    }
    else display as error "hetprobit failed or did not converge on implicate `m' (return code `rc'): its rows are left out"
    display as text "pooled scale model, implicate `m': done"
}
postclose `results'

* --- differences between the periods, within each implicate
use "`longfile'", clear
keep if table == "probit"
keep sample item stat m est v
reshape wide est v, i(item stat m) j(sample) string
gen double est = estpost - estpre
gen double v   = vpost + vpre
gen str8  sample = "diff"
gen str12 table  = "probit"
gen double lambda = .
keep table sample item stat lambda est v m
save "`diffs'"
use "`longfile'", clear
append using "`diffs'"

* --- Rubin's rules
collapse (mean) est within=v (sd) sd_est=est (count) n_imp=est (firstnm) lambda, by(table sample item stat)
quietly count if n_imp != 5
if r(N) > 0 {
    display as error "rows without all five implicates are dropped:"
    list table sample item stat n_imp if n_imp != 5, noobs
    drop if n_imp != 5
}
gen double se = sqrt(within + (1 + 1/n_imp)*sd_est^2)
keep table sample item stat lambda est se
order table sample item stat lambda est se
sort table item sample stat
list, noobs sepby(table item)
export delimited using "$root/output/tables/probit_scale.csv", replace
display as result "Step 1.7: written to output/tables/probit_scale.csv"
