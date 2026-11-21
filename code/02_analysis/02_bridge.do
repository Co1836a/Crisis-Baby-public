* Bridge table, Stata part (decision 37): from the thesis numbers to the corrected specification, one
* fix at a time. For every step in $bridge_run the data are rebuilt under that step's profile
* (config/config.do) and the thesis regressions are re-estimated at the thesis lambdas, so each row
* differs from the row above by exactly one change.
*   Thesis Table 2: participation (probit), risky share (OLS, participants), risk tolerance (ordered probit)
*   Thesis Table 3: participation before and after 2008
*   Thesis Tables 7 and 8: taxable and retirement participation, pooled, before and after 2008
* All five implicates, Rubin's rules, robust standard errors, SCF weights: the thesis inference, kept on
* purpose so that only the listed change moves a number. Step 1.4 replaces the standard errors later.
* Run by "do run_all.do bridge" (run_stata_bridge.bat). About three minutes per step.
* Out: data/derived/profiles/<step>/bridge_results.dta   one file per step, so a failed step loses nothing
*      data/derived/profiles/<step>/scf_households.dta, experience_lookup.dta   read by 03_bridge_table.py
*      output/tables/bridge_stata.csv                    all steps, long format
* The lambda that each step would choose is computed in Python (code/02_analysis/03_bridge_table.py),
* which also writes the table (output/tables/bridge_table.md).
set varabbrev off

* bridge_fit: one regression on each implicate, combined with Rubin's rules, posted as one row.
capture program drop bridge_fit
program define bridge_fit
    syntax , results(name) outcome(string) sample(string) cmd(name) depvar(varname) lambda(real) ///
             controls(string asis) [cond(string asis)]
    if `"`cond'"' == "" local cond "1"
    lambda_index `lambda'
    local A "`r(A)'"
    tempname B V
    matrix `B' = J(5, 1, .)
    matrix `V' = J(5, 1, .)
    forvalues m = 1/5 {
        quietly `cmd' `depvar' `A' `controls' if implicate == `m' & (`cond') [pw=wgt], vce(robust)
        matrix `B'[`m', 1] = _b[`A']
        matrix `V'[`m', 1] = _se[`A']^2
        if `m' == 1 local n1 = e(N)
    }
    rubin_scalar `B' `V'
    display as text %-10s "$profile" %-16s "`outcome'" %-8s "`sample'" " lambda " %4.1f `lambda' ///
        "  beta " %8.3f r(b) " (" %6.3f r(se) ")   N1 " %6.0f `n1'
    post `results' ("$profile") ("`outcome'") ("`sample'") (`lambda') (r(b)) (r(se)) (`n1')
end

* bridge_estimates: every row of one step, on the profile that is currently in force.
capture program drop bridge_estimates
program define bridge_estimates
    args results
    use "$derived/scf_analysis.dta", clear
    gen byte implicate = mod(y1, 10)
    foreach s in hs somecol college {
        gen byte educ_`s' = educ_`s'_$educ_coding
    }
    gen double log_income_sq = log_income^2
    gen double log_liq_sq    = log_liq^2
    * Risk tolerance. X3014 as asked runs from 1 (substantial risk) to 4 (no risk). The thesis regression
    * used it as it is (audit, problem 2); the corrected scale is reversed, so that higher = more tolerant.
    if      "$risk_scale" == "thesis"    gen byte risktol = risk_tolerance
    else if "$risk_scale" == "corrected" gen byte risktol = 5 - risk_tolerance
    else {
        display as error "risk_scale must be thesis or corrected"
        exit 198
    }

    * Thesis control sets: Block_B2 (controls_part, controls_full) and Block_E
    local part log_income log_income_sq i.year#c.log_liq i.year#c.log_liq_sq i.age            ///
               educ_hs educ_somecol educ_college married_d kids kids_sq race_white            ///
               retired self_employed has_db_pension has_dc_pension i.year
    local full log_income log_income_sq i.year#c.log_liq i.year#c.log_liq_sq i.age            ///
               educ_hs educ_somecol educ_college married_d kids kids_sq race_white            ///
               retired self_employed has_db_pension has_dc_pension pct_liq_in_dc i.year
    local pooled "1"
    local pre    "year < $post_start"
    local post   "year >= $post_start"

    * Participation: Table 2 column 1 and Table 3, each at its thesis lambda
    foreach s in pooled pre post {
        bridge_fit, results(`results') outcome(participation) sample(`s') cmd(probit)          ///
            depvar(stock_participation) lambda(${thesis_lambda_`s'}) controls(`part') cond(``s'')
    }
    * Risky share among participants and risk tolerance: Table 2 columns 2 and 3
    bridge_fit, results(`results') outcome(risky_share) sample(pooled) cmd(regress)            ///
        depvar(risky_share) lambda($thesis_lambda_share) controls(`full') cond(stock_participation == 1)
    bridge_fit, results(`results') outcome(risk_tolerance) sample(pooled) cmd(oprobit)         ///
        depvar(risktol) lambda($thesis_lambda_risk) controls(`full')
    * Taxable and retirement participation: Tables 7 and 8, all at one lambda
    foreach account in taxable retirement {
        foreach s in pooled pre post {
            bridge_fit, results(`results') outcome(`account') sample(`s') cmd(probit)          ///
                depvar(`account'_participation) lambda($thesis_lambda_account) controls(`part') cond(``s'')
        }
    }

    * Descriptive rows (implicate 1, weighted, as in thesis Table 1): what the deflation and the
    * retirement-equity fixes change before any regression.
    foreach v in stock_participation taxable_participation retirement_participation real_income {
        quietly summarize `v' if implicate == 1 [aw=wgt]
        post `results' ("$profile") ("mean_`v'") ("pooled") (.) (r(mean)) (.) (r(N))
    }
    * Share of "retirement participants" who hold no retirement equity by the Fed's measure (audit, problem 4)
    gen byte no_reteq = reteq <= 0
    foreach y of global waves {
        quietly summarize no_reteq if implicate == 1 & retirement_participation == 1 & year == `y' [aw=wgt]
        post `results' ("$profile") ("ret_part_without_reteq") ("`y'") (.) (r(mean)) (.) (r(N))
    }
end

* --- one step at a time
foreach p of global bridge_run {
    display _newline(2) "=================== bridge step: `p' ==================="
    use_profile `p'
    foreach script in 01_build/01_returns 01_build/02_clean_scf 01_build/03_experience {
        do "$root/code/`script'.do"
    }
    tempname results
    postfile `results' str12 profile str32 outcome str8 sample double(lambda b se n_imp1) ///
             using "$derived/bridge_results.dta", replace
    bridge_estimates `results'
    postclose `results'
    * The merged analysis file is large (0.3 GB) and Python rebuilds it from the two small files; only the
    * thesis profile keeps it, for the Gate 0 test.
    if "`p'" != "thesis" capture erase "$derived/scf_analysis.dta"
}

* --- all steps into one file, in bridge order
clear
local k = 0
foreach p of global bridge_steps {
    local ++k
    capture confirm file "$root/data/derived/profiles/`p'/bridge_results.dta"
    if _rc {
        display as text "bridge step `p': no results yet"
        continue
    }
    append using "$root/data/derived/profiles/`p'/bridge_results.dta"
    capture confirm variable step
    if _rc gen byte step = .
    replace step = `k' if profile == "`p'"
}
order step
sort step, stable
format b se %12.6f
export delimited using "$root/output/tables/bridge_stata.csv", replace
list step profile outcome sample lambda b se if !missing(se), noobs sepby(step)
use_profile main
