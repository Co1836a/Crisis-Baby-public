* lambda_index <lambda>
*   Finds a value of lambda on the grid of config/config.do (lambda_min + j*lambda_step, j = 0, ..., lambda_n-1).
*   Returns r(j), the grid position, and r(A), the name of the experienced-return column A_j in
*   experience_lookup.dta. Stops with error 198 if the value is not on the grid.
*   Scripts name lambda by value and call this, so widening or shifting the grid cannot silently
*   change which lambda a table uses.
set varabbrev off
capture program drop lambda_index
program define lambda_index, rclass
    args lambda
    if real("`lambda'") >= . {
        display as error "lambda_index needs a number, got: `lambda'"
        exit 198
    }
    local j = round((`lambda' - ($lambda_min))/$lambda_step)
    if `j' < 0 | `j' > $lambda_n - 1 | abs(($lambda_min) + `j'*$lambda_step - (`lambda')) > 1e-8 {
        display as error "lambda `lambda' is not on the grid $lambda_min + j*$lambda_step, j = 0, ..., " $lambda_n - 1
        exit 198
    }
    return scalar j = `j'
    return local A "A_`j'"
end

* lambda_choice <outcome> <sample> [<form>]
*   The lambda (or the parameter of another weighting form) that a table uses, under the rule set by
*   lambda_rule in config/config.do. Returns r(lambda). Python twin: code/lib/lambda_rule.py.
*     thesis  power form: the thesis lambdas (thesis_lambda_* in config/config.do), as in the bridge table.
*             Other forms have no thesis value in config: the parameter that is best on implicate 1 (the
*             thesis rule), from output/tables/lambda_choice.csv.
*     sum5    the grid point with the highest log-likelihood summed over the five implicates, for this
*             outcome and sample, from output/tables/lambda_choice.csv (code/02_analysis/10_lambda_search.py).
*   <outcome> participation, taxable, retirement, part_<pension control>, risky_share, share_all or
*   risk_tolerance (the names in output/tables/lambda_choice.csv); <sample> pooled, pre or post;
*   <form> power (default), exp or hyp. A fourth word, searched, always reads the grid search, also for the
*   power form under the thesis rule (the lambda that is best on implicate 1 of the data as they are now).
capture program drop lambda_choice
program define lambda_choice, rclass
    args outcome sample form source
    if "`form'" == "" local form "power"
    if !inlist("$lambda_rule", "thesis", "sum5") {
        display as error "lambda_rule must be thesis or sum5"
        exit 198
    }
    if "$lambda_rule" == "thesis" & "`form'" == "power" & "`source'" != "searched" {
        local key "`sample'"
        if inlist("`outcome'", "taxable", "retirement") local key "account"
        if inlist("`outcome'", "risky_share", "share_all") local key "share"
        if "`outcome'" == "risk_tolerance" local key "risk"
        local value "${thesis_lambda_`key'}"
        if "`value'" == "" {
            display as error "config/config.do has no thesis_lambda_`key'"
            exit 198
        }
        return scalar lambda = `value'
        exit
    }
    local rule "sum5"
    if "$lambda_rule" == "thesis" local rule "imp1"
    local lam = .
    tempname choice
    frame create `choice'
    frame `choice' {
        quietly import delimited using "$root/output/tables/lambda_choice.csv", clear varnames(1) asdouble
        quietly keep if form == "`form'" & outcome == "`outcome'" & sample == "`sample'" & rule == "`rule'"
        if _N == 1 local lam = param[1]
    }
    frame drop `choice'
    if `lam' >= . {
        display as error "output/tables/lambda_choice.csv has no single row for `form' `outcome' `sample' (rule `rule')"
        exit 198
    }
    return scalar lambda = `lam'
end

* form_column <form> <parameter>
*   Name of the experienced-return column for a weighting form at a parameter value: A_j for the power form
*   (experience_lookup.dta, lambda grid), exp_j or hyp_j for the exponential and hyperbolic forms
*   (experience_forms.dta, grid <form>_min + j*<form>_step). Returns r(col). Error 198 off the grid.
capture program drop form_column
program define form_column, rclass
    args form param
    if "`form'" == "power" {
        lambda_index `param'
        return local col "`r(A)'"
        exit
    }
    if !inlist("`form'", "exp", "hyp") | real("`param'") >= . {
        display as error "form_column needs power, exp or hyp and a number, got: `form' `param'"
        exit 198
    }
    local gmin  "${`form'_min}"
    local gstep "${`form'_step}"
    local gn    "${`form'_n}"
    local j = round((`param' - (`gmin'))/`gstep')
    if `j' < 0 | `j' > `gn' - 1 | abs((`gmin') + `j'*`gstep' - (`param')) > 1e-8 {
        display as error "parameter `param' is not on the `form' grid `gmin' + j*`gstep', j = 0, ..., " `gn' - 1
        exit 198
    }
    return local col "`form'_`j'"
end
