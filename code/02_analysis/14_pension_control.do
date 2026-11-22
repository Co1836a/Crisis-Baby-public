* Step 1.5: plan eligibility replaces the holding of an account plan as the pension control.
* The participation probit under each value of the pension_control switch (config/config.do):
*   thesis       holds an account-type plan (has_dc_pension), which is partly the outcome itself
*   eligibility  head or spouse in a plan on the current job, or eligible for one (plan_eligible); main
*   offered      the employer offers a plan (plan_offered)
*   none         no account-plan control
* Defined-benefit coverage is a control in every row. Each specification is estimated in each sample at the
* lambda that the main specification chooses (item main_lambda: only the control differs between rows) and
* at the lambda that the specification itself chooses (item own_lambda; searches part_<name> of
* code/02_analysis/10_lambda_search.py). Also the share of households with each pension variable, by wave.
* In:  $derived/scf_analysis.dta (with wgt_norm, plan_eligible, plan_offered); output/tables/lambda_choice.csv
* Out: output/tables/pension_control.csv   table (coef, share), spec, sample, item, lambda, b, se (experienced
*        return; Rubin's rules, robust standard errors), b_control, se_control (the control that the row adds),
*        ll_mean5 (weights averaging one), n (coef: observations on implicate 1; share: rows of the wave)
* Python twin and check: code/02_analysis/14_pension_control.py (python, compare, table).
set varabbrev off

capture program drop post_pension
program define post_pension
    args results spec sample item lambda control cond
    tempname B V LL N R b se bc sec llmean
    lambda_index `lambda'
    local regs "`r(A)'"
    if "`control'" != "." local regs "`regs' `control'"
    local k : word count `regs'
    participation_controls none
    local base "`r(controls)'"
    fit5 stock_participation, regressors(`regs') controls(`base') cond(`cond') wvar(wgt_norm)
    matrix `B'  = r(B)
    matrix `V'  = r(V)
    matrix `LL' = r(ll)
    matrix `N'  = r(N)
    matrix `R'  = J(1, `k', 0)
    matrix `R'[1, 1] = 1
    rubin_contrast `B' `V' `R'
    scalar `b'   = r(b)
    scalar `se'  = r(se)
    scalar `bc'  = .
    scalar `sec' = .
    if `k' == 2 {
        matrix `R' = (0, 1)
        rubin_contrast `B' `V' `R'
        scalar `bc'  = r(b)
        scalar `sec' = r(se)
    }
    mata: st_numscalar("`llmean'", mean(st_matrix("`LL'")))
    post `results' ("coef") ("`spec'") ("`sample'") ("`item'") (`lambda') (`b') (`se') (`bc') (`sec') ///
        (`llmean') (`N'[1, 1])
    display as text %-12s "`spec'" %-8s "`sample'" %-12s "`item'" " lambda " %5.1f `lambda' ///
        "  beta " %8.3f `b' " (" %6.3f `se' ")  control " %7.3f `bc' " (" %6.3f `sec' ")"
end

use_analysis
confirm variable wgt_norm plan_eligible plan_offered has_dc_pension has_db_pension

local pooled "1"
local pre    "year < $post_start"
local post   "year >= $post_start"
local control_thesis      "has_dc_pension"
local control_eligibility "plan_eligible"
local control_offered     "plan_offered"
local control_none        "."

tempname results
postfile `results' str8 table str16 spec str8 sample str12 item ///
    double(lambda b se b_control se_control ll_mean5 n) using "$derived/pension_control.dta", replace

foreach spec in thesis eligibility offered none {
    foreach s in pooled pre post {
        lambda_choice participation `s'
        local lam_main = r(lambda)
        local lam_own = `lam_main'
        if "`spec'" != "$pension_control" {
            lambda_choice part_`spec' `s'
            local lam_own = r(lambda)
        }
        post_pension `results' `spec' `s' main_lambda `lam_main' `control_`spec'' "``s''"
        post_pension `results' `spec' `s' own_lambda  `lam_own'  `control_`spec'' "``s''"
    }
}

* Share of households with each pension variable, by wave: all five implicates, SCF weights
foreach v in has_db_pension has_dc_pension plan_eligible plan_offered {
    foreach y of global waves {
        quietly summarize `v' if year == `y' [aw=wgt]
        post `results' ("share") ("`v'") ("`y'") ("mean") (.) (r(mean)) (.) (.) (.) (.) (r(N))
    }
}
postclose `results'

use "$derived/pension_control.dta", clear
export delimited using "$root/output/tables/pension_control.csv", replace
display as result "Step 1.5: written to output/tables/pension_control.csv"
