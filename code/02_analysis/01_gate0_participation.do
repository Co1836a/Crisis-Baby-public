* Gate 0: the participation probit of thesis Tables 2 and 3, five implicates, Rubin's rules.
* In:  data/derived/scf_analysis.dta
* Out: output/tables/gate0_comparison.csv   rebuilt estimates next to the thesis numbers
* The comparison is meaningful only under the thesis settings in config/config.do.

use "$root/data/derived/scf_analysis.dta", clear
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
         using "$root/data/derived/gate0_results.dta", replace

capture program drop gate0_case
program define gate0_case
    args results label j cond thesis_b thesis_se
    tempname B V
    matrix `B' = J(5, 1, .)
    matrix `V' = J(5, 1, .)
    forvalues m = 1/5 {
        quietly probit stock_participation A_`j' $controls if implicate == `m' & `cond' [pw=wgt], vce(robust)
        matrix `B'[`m', 1] = _b[A_`j']
        matrix `V'[`m', 1] = _se[A_`j']^2
        if `m' == 1 {
            local b1  = _b[A_`j']
            local n1  = e(N)
            local ll1 = e(ll)
        }
    }
    rubin_scalar `B' `V'
    display as text %-10s "`label'" " lambda " %3.1f ($lambda_min + `j'*$lambda_step)        ///
        "  beta " %7.3f r(b) " (" %5.3f r(se) ")   thesis " %7.3f `thesis_b' " (" %5.3f `thesis_se' ")" ///
        "   N1 " %6.0f `n1' "  LL1 " %14.0fc `ll1'
    post `results' ("`label'") ($lambda_min + `j'*$lambda_step) (r(b)) (r(se)) (`b1') (`n1') (`ll1') ///
        (`thesis_b') (`thesis_se')
end

gate0_case `results' pooled   10 "year>=1989" 7.991 1.689
gate0_case `results' pre2008  12 "year<=2007" 8.985 2.199
gate0_case `results' post2008  0 "year>=2010" 3.410 2.538
postclose `results'

use "$root/data/derived/gate0_results.dta", clear
gen double diff_b  = b - thesis_b
gen double diff_se = se - thesis_se
gen byte   match   = abs(diff_b) < 0.0005 & abs(diff_se) < 0.0005
format b se b_imp1 thesis_b thesis_se %9.3f
format diff_b diff_se %9.5f
format ll_imp1 %15.0fc
list sample lambda b se thesis_b thesis_se match, noobs
export delimited using "$root/output/tables/gate0_comparison.csv", replace
quietly count if match == 0
if r(N) == 0 display as result "GATE 0 (Tables 2 and 3, experience coefficient): PASS"
else         display as error  "GATE 0: " r(N) " of " _N " rows do not match to three decimals"
