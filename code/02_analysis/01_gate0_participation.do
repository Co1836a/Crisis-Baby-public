* Gate 0: the participation probit of thesis Tables 2 and 3, five implicates, Rubin's rules.
* In:  $derived/scf_analysis.dta, built under the thesis profile (config/config.do, profile_thesis)
* Out: $derived/gate0_results.dta
*      output/tables/gate0_comparison.csv   rebuilt estimates next to the thesis numbers
* Run by tests/stata/test_gate0.do. It refuses any profile but "thesis": the comparison means nothing
* under other settings. Lambda is named by value (thesis_lambda_* in config/config.do) and found on the
* grid by lambda_index, so the grid can be widened without changing which lambda is compared.
* Stops with error 9 if any of the six numbers differs from the thesis at three decimals.
set varabbrev off

if "$profile" != "thesis" {
    display as error "01_gate0_participation.do runs under the thesis profile only (use_profile thesis)"
    exit 198
}

use "$derived/scf_analysis.dta", clear
gen byte implicate = mod(y1, 10)
foreach s in hs somecol college {
    gen byte educ_`s' = educ_`s'_$educ_coding
}
gen double log_income_sq = log_income^2
gen double log_liq_sq    = log_liq^2

global controls log_income log_income_sq i.year#c.log_liq i.year#c.log_liq_sq i.age        ///
                educ_hs educ_somecol educ_college married_d kids kids_sq race_white        ///
                retired self_employed has_db_pension has_dc_pension i.year

tempname results
postfile `results' str12 sample double(lambda b se b_imp1 n_imp1 ll_imp1 thesis_b thesis_se) ///
         using "$derived/gate0_results.dta", replace

capture program drop gate0_case
program define gate0_case
    args results label lambda cond thesis_b thesis_se
    lambda_index `lambda'
    local A "`r(A)'"
    tempname B V
    matrix `B' = J(5, 1, .)
    matrix `V' = J(5, 1, .)
    forvalues m = 1/5 {
        quietly probit stock_participation `A' $controls if implicate == `m' & `cond' [pw=wgt], vce(robust)
        matrix `B'[`m', 1] = _b[`A']
        matrix `V'[`m', 1] = _se[`A']^2
        if `m' == 1 {
            local b1  = _b[`A']
            local n1  = e(N)
            local ll1 = e(ll)
        }
    }
    rubin_scalar `B' `V'
    display as text %-10s "`label'" " lambda " %3.1f `lambda' " (`A')"                        ///
        "  beta " %7.3f r(b) " (" %5.3f r(se) ")   thesis " %7.3f `thesis_b' " (" %5.3f `thesis_se' ")" ///
        "   N1 " %6.0f `n1' "  LL1 " %14.0fc `ll1'
    post `results' ("`label'") (`lambda') (r(b)) (r(se)) (`b1') (`n1') (`ll1') (`thesis_b') (`thesis_se')
end

* Thesis Table 2 (pooled) and Table 3 (before and after 2008): coefficient and standard error as printed.
gate0_case `results' pooled   $thesis_lambda_pooled "year < ."            7.991 1.689
gate0_case `results' pre2008  $thesis_lambda_pre    "year < $post_start"  8.985 2.199
gate0_case `results' post2008 $thesis_lambda_post   "year >= $post_start" 3.410 2.538
postclose `results'

use "$derived/gate0_results.dta", clear
gen double diff_b  = b - thesis_b
gen double diff_se = se - thesis_se
gen byte   match   = abs(diff_b) < 0.0005 & abs(diff_se) < 0.0005
format b se b_imp1 thesis_b thesis_se %9.3f
format diff_b diff_se %9.5f
format ll_imp1 %15.0fc
list sample lambda b se thesis_b thesis_se match, noobs
export delimited using "$root/output/tables/gate0_comparison.csv", replace
quietly count if match == 0
if r(N) > 0 {
    display as error "GATE 0: " r(N) " of " _N " rows do not match the thesis to three decimals"
    exit 9
}
display as result "GATE 0 (Tables 2 and 3, experience coefficient): PASS"
