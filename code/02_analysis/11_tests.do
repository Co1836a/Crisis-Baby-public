* Step 1.1: every test combined across the five implicates (thesis Tables 6 and 9).
* In:  $derived/scf_analysis.dta, $derived/experience_forms.dta (main build)
* Out: output/tables/tests_rubin.csv   long format, one row per estimate or test:
*        table  sample  spec  lambda  item  b  se  stat  df1  df2  p  lo  hi
* Gains and losses (Table 6): participation probit with the experienced return split into the part from
*   years with a positive real return and the part from years with a negative one. The difference of the
*   two coefficients and its variance are computed within each implicate, from that implicate's covariance
*   matrix, and combined with Rubin's rules; "both zero" is the D1 test of Li, Raghunathan and Rubin (1991).
* Step function (Table 9): plain average returns in S equal pieces of each history, entered together.
*   "All pieces equal" is a D1 test with S-1 restrictions.
* Rows whose item ends in _imp1 repeat what the thesis did, a Wald test on implicate 1 alone, for comparison.
* Lambda (gains and losses only): under lambda_rule = thesis, the pooled thesis lambda in all three samples,
*   as in the thesis; under sum5, the lambda that the participation probit of the same sample chooses, so
*   that the symmetric model is the nested null.
* Python twin and check: code/02_analysis/11_tests.py (python, compare, table).
set varabbrev off

* post_rubin: Rubin's rules for one combination R b (R is 1 x k)
capture program drop post_rubin
program define post_rubin
    args results table sample spec lambda item B V R
    rubin_contrast `B' `V' `R'
    post `results' ("`table'") ("`sample'") ("`spec'") (`lambda') ("`item'") ///
        (r(b)) (r(se)) (r(t)) (.) (r(df)) (r(p)) (r(lo)) (r(hi))
end

* post_coefficient: Rubin's rules for coefficient number j
capture program drop post_coefficient
program define post_coefficient
    args results table sample spec lambda item B V j
    tempname R
    matrix `R' = J(1, colsof(`B'), 0)
    matrix `R'[1, `j'] = 1
    post_rubin `results' `table' `sample' `spec' `lambda' `item' `B' `V' `R'
end

* post_joint: D1 test of R b = 0 across the implicates, and the Wald chi-squared on implicate 1
capture program drop post_joint
program define post_joint
    args results table sample spec lambda item B V R
    tempname F df1 df2 pF chi2 p1
    rubin_contrast `B' `V' `R'
    scalar `F'    = r(F)
    scalar `df1'  = r(df1)
    scalar `df2'  = r(df2)
    scalar `pF'   = r(pF)
    scalar `chi2' = r(chi2_imp1)
    scalar `p1'   = r(p_imp1)
    post `results' ("`table'") ("`sample'") ("`spec'") (`lambda') ("`item'") ///
        (.) (.) (`F') (`df1') (`df2') (`pF') (.) (.)
    post `results' ("`table'") ("`sample'") ("`spec'") (`lambda') ("`item'_imp1") ///
        (.) (.) (`chi2') (`df1') (.) (`p1') (.) (.)
end

use_analysis

local pooled "1"
local pre    "year < $post_start"
local post   "year >= $post_start"
local name2 "halves"
local name3 "thirds"
local name4 "quarters"

tempname results
postfile `results' str16 table str8 sample str12 spec double lambda str24 item ///
    double(b se stat df1 df2 p lo hi) using "$derived/tests_rubin.dta", replace

foreach s in pooled pre post {
    display _newline "--- `s' ---"

    * Gains and losses
    if "$lambda_rule" == "thesis" lambda_choice participation pooled
    else                          lambda_choice participation `s'
    local lam = r(lambda)
    lambda_index `lam'
    local j = r(j)

    fit5 stock_participation, regressors(A_`j') controls($controls_part) cond(``s'')
    matrix B = r(B)
    matrix V = r(V)
    post_coefficient `results' gains_losses `s' symmetric `lam' experience B V 1

    fit5 stock_participation, regressors(Apos_`j' Aneg_`j') controls($controls_part) cond(``s'')
    matrix B = r(B)
    matrix V = r(V)
    post_coefficient `results' gains_losses `s' asymmetric `lam' gains  B V 1
    post_coefficient `results' gains_losses `s' asymmetric `lam' losses B V 2
    matrix R = (1, -1)
    post_rubin `results' gains_losses `s' asymmetric `lam' gains_minus_losses B V R
    post_joint `results' gains_losses `s' asymmetric `lam' equal B V R
    matrix R = I(2)
    post_joint `results' gains_losses `s' asymmetric `lam' joint_zero B V R

    * Step function
    foreach S of global segment_specs {
        local segs ""
        forvalues i = 1/`S' {
            local segs "`segs' seg`S'_`i'"
        }
        fit5 stock_participation, regressors(`segs') controls($controls_part) cond(``s'')
        matrix B = r(B)
        matrix V = r(V)
        forvalues i = 1/`S' {
            post_coefficient `results' step_function `s' `name`S'' . segment`i' B V `i'
        }
        matrix R = J(1, `S', 0)
        matrix R[1, `S'] = 1
        matrix R[1, 1]   = -1
        post_rubin `results' step_function `s' `name`S'' . recent_minus_earliest B V R
        matrix R = J(`S' - 1, 1, -1), I(`S' - 1)
        post_joint `results' step_function `s' `name`S'' . all_equal B V R
    }
}
postclose `results'

use "$derived/tests_rubin.dta", clear
format b se stat p lo hi %10.4f
format df2 %12.1f
list table sample spec lambda item b se stat df1 df2 p, noobs sepby(sample spec)
format b se stat df1 df2 p lo hi lambda %21.0g
export delimited using "$root/output/tables/tests_rubin.csv", replace
display as result "Step 1.1 tests: written to output/tables/tests_rubin.csv"
