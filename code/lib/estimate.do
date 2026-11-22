* Shared by the Phase 1 analysis scripts (code/02_analysis/1x_*.do). Loaded by run_all.do.
*
* pension_controls [name]
*   The pension controls under a value of the pension_control switch (config/config.do; default: the value in
*   force): thesis, eligibility, offered or none. Returns r(vars). Defined-benefit coverage is in every set.
*
* participation_controls [name]
*   Every control of the participation probit (thesis Block_B2) with the pension controls of `name'.
*   Returns r(controls). Python twin of both: PENSION_CONTROLS and thesis_design in code/lib/analysis_data.py.
*
* use_analysis
*   Loads the analysis file of the profile in force with what every script needs: implicate, the education
*   dummies of the coding in force, squared terms, risk tolerance on the scale in force (risktol), and the
*   step-function columns of experience_forms.dta.
*   Sets $controls_part, the controls of the participation probit under the pension_control in force.
*
* fit5 depvar, regressors(varlist) [controls() cond() cmd() wvar() vce()]
*   Fits cmd (default probit; also regress, fracreg probit, oprobit) of depvar on the regressors and the
*   controls on each of the five implicates, with weights wvar (default wgt) and the variance vce (default
*   robust; e.g. cluster cluster_id). The regressors come first, so their coefficients are the first columns
*   of e(b). Returns
*     r(B)   5 x k    coefficients of the regressors, one row per implicate
*     r(V)   5k x k   their covariance matrices, stacked (the layout rubin_contrast expects)
*     r(ll)  5 x 1    log-likelihoods (on the scale of the weights)
*     r(N)   5 x 1    observations
*     r(K)   5 x 1    number of estimated parameters (rank of the covariance matrix)
set varabbrev off

capture program drop pension_controls
program define pension_controls, rclass
    args name
    if "`name'" == "" local name "$pension_control"
    if      "`name'" == "thesis"      local vars "has_db_pension has_dc_pension"
    else if "`name'" == "eligibility" local vars "has_db_pension plan_eligible"
    else if "`name'" == "offered"     local vars "has_db_pension plan_offered"
    else if "`name'" == "none"        local vars "has_db_pension"
    else {
        display as error "pension_control must be thesis, eligibility, offered or none, got: `name'"
        exit 198
    }
    return local vars "`vars'"
end

capture program drop participation_controls
program define participation_controls, rclass
    args name
    pension_controls `name'
    local pension "`r(vars)'"
    return local controls "log_income log_income_sq i.year#c.log_liq i.year#c.log_liq_sq i.age educ_hs educ_somecol educ_college married_d kids kids_sq race_white retired self_employed `pension' i.year"
end

capture program drop use_analysis
program define use_analysis
    use "$derived/scf_analysis.dta", clear
    gen byte implicate = mod(y1, 10)
    foreach s in hs somecol college {
        gen byte educ_`s' = educ_`s'_$educ_coding
    }
    gen double log_income_sq = log_income^2
    gen double log_liq_sq    = log_liq^2
    * Risk tolerance. X3014 as asked runs from 1 (substantial risk) to 4 (no risk); the corrected scale is
    * reversed, so that higher = more tolerant (audit, problem 2).
    if      "$risk_scale" == "thesis"    gen byte risktol = risk_tolerance
    else if "$risk_scale" == "corrected" gen byte risktol = 5 - risk_tolerance
    else {
        display as error "risk_scale must be thesis or corrected"
        exit 198
    }
    merge m:1 year age using "$derived/experience_forms.dta", keep(master match)
    assert _merge == 3
    drop _merge
    sort year y1
    participation_controls
    global controls_part "`r(controls)'"
end

capture program drop fit5
program define fit5, rclass
    syntax varname, regressors(varlist) [controls(string asis) cond(string asis) cmd(string) wvar(varname) ///
        vce(string)]
    if `"`cond'"' == "" local cond "1"
    if "`cmd'" == ""    local cmd "probit"
    if "`wvar'" == ""   local wvar "wgt"
    if "`vce'" == ""    local vce "robust"
    local k : word count `regressors'
    tempname B V ll N K b v
    matrix `B'  = J(5, `k', .)
    matrix `V'  = J(5*`k', `k', .)
    matrix `ll' = J(5, 1, .)
    matrix `N'  = J(5, 1, .)
    matrix `K'  = J(5, 1, .)
    forvalues m = 1/5 {
        quietly `cmd' `varlist' `regressors' `controls' if implicate == `m' & (`cond') [pw=`wvar'], vce(`vce')
        matrix `b' = e(b)
        matrix `v' = e(V)
        matrix `B'[`m', 1] = `b'[1, 1..`k']
        matrix `V'[(`m' - 1)*`k' + 1, 1] = `v'[1..`k', 1..`k']
        matrix `ll'[`m', 1] = e(ll)
        matrix `N'[`m', 1]  = e(N)
        matrix `K'[`m', 1]  = e(rank)
    }
    return matrix B  = `B'
    return matrix V  = `V'
    return matrix ll = `ll'
    return matrix N  = `N'
    return matrix K  = `K'
end
