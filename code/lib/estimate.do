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
*
* replicate_check_weights
*   Adds rw1 ... rw$rep_check to the analysis data in memory: the first replicate weights of each household
*   (WT1Br x MMr, 0 where the household was not drawn in the replicate; code/lib/replicate.py), with which a
*   script re-estimates the first replicate fits of the Python loop as its check.
*
* twoperiod_terms profile lambda_pre lambda_post
*   The regressors of the two-period model of plan Step 2.1 (Python twin: code/lib/twoperiod.py): A_pre2008 and
*   A_post2008, the experienced return at lambda_pre on the waves before post_start and at lambda_post on the
*   waves from post_start, zero elsewhere; and the terms that let the age profile differ after 2008:
*     common  none          tilt  age_tilt_post = post2008 x (age - middle of the age range)/10
*     period  agepost_<a> = post2008 x (age == a) for every age but the lowest
*   Returns r(terms).
*
* twoperiod_fit profile lambda_pre lambda_post [check]
*   Fits that model (participation probit, controls of the main specification, wgt_norm) on the five implicates.
*   Returns, for x = pre, post (the two slopes) and diff (after less before):
*     r(b_x) r(se_x)                                        Rubin's rules, robust variances
*     r(serep_x) r(dfrep_x) r(lorep_x) r(hirep_x) r(prep_x)  the replicate recipe of Step 1.4: V_rep from the Python
*                                                           loop (output/tables/replicate_draws_two.csv), 95% interval, p
*   and r(ll) (mean log-likelihood of the five implicates), r(k) (parameters), r(q) (profile terms), r(nrep),
*   r(B) and r(V) (slopes and profile terms, in the layout of rubin_contrast). With the word check and rw1 ... in
*   memory, r(check_pre_#) and r(check_post_#): the slopes with each of the first rep_check replicate weights.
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

capture program drop replicate_check_weights
program define replicate_check_weights
    local K = $rep_check
    tempfile rw
    preserve
    local first = 1
    foreach y of global waves {
        local yy = substr("`y'", 3, 2)
        local file "p`yy'_rw1.dta"
        if `y' == 2001 local file "scf2001rw1s.dta"
        local wt ""
        local mm ""
        forvalues r = 1/`K' {
            local wt "`wt' wt1b`r'"
            local mm "`mm' mm`r'"
        }
        * Names: lower case in 2001 and 2019; upper case with YY1 in 1992-2016; upper case with XX1 in 1989
        capture use yy1 `wt' `mm' using "$root/data/raw/scf/replicate_weights/`file'", clear
        if _rc {
            capture use YY1 `=upper("`wt' `mm'")' using "$root/data/raw/scf/replicate_weights/`file'", clear
            if _rc use XX1 `=upper("`wt' `mm'")' using "$root/data/raw/scf/replicate_weights/`file'", clear
            rename *, lower
            capture rename xx1 yy1
        }
        confirm variable yy1
        forvalues r = 1/`K' {
            gen double rw`r' = cond(missing(wt1b`r'), 0, wt1b`r'*mm`r')
        }
        keep yy1 rw*
        gen int year = `y'
        if `first' == 0 append using `rw'
        save `rw', replace
        local first = 0
    }
    restore
    merge m:1 year yy1 using `rw', keep(master match)
    assert _merge == 3 if implicate == 1
    drop _merge
end

capture program drop twoperiod_terms
program define twoperiod_terms, rclass
    args profile lam_pre lam_post
    if !inlist("`profile'", "common", "tilt", "period") {
        display as error "twoperiod_terms: the profile must be common, tilt or period, got: `profile'"
        exit 198
    }
    capture confirm variable post2008
    if _rc gen byte post2008 = year >= $post_start
    lambda_index `lam_pre'
    local Apre "`r(A)'"
    lambda_index `lam_post'
    local Apost "`r(A)'"
    capture drop A_pre2008
    capture drop A_post2008
    gen double A_pre2008  = `Apre'*(1 - post2008)
    gen double A_post2008 = `Apost'*post2008
    local terms ""
    if "`profile'" == "tilt" {
        capture confirm variable age_tilt_post
        if _rc gen double age_tilt_post = post2008*(age - ($age_min + $age_max)/2)/10
        local terms "age_tilt_post"
    }
    if "`profile'" == "period" {
        local lowest = $age_min + 1
        forvalues a = `lowest'/$age_max {
            capture confirm variable agepost_`a'
            if _rc gen byte agepost_`a' = post2008*(age == `a')
            local terms "`terms' agepost_`a'"
        }
    }
    return local terms "`terms'"
end

capture program drop twoperiod_fit
program define twoperiod_fit, rclass
    args profile lam_pre lam_post check
    twoperiod_terms `profile' `lam_pre' `lam_post'
    local terms "`r(terms)'"
    local q : word count `terms'
    local k = 2 + `q'
    tempname B V K LL R D Vr llmean one draws
    fit5 stock_participation, regressors(A_pre2008 A_post2008 `terms') controls($controls_part) wvar(wgt_norm)
    matrix `B'  = r(B)
    matrix `V'  = r(V)
    matrix `K'  = r(K)
    matrix `LL' = r(ll)
    mata: st_numscalar("`llmean'", mean(st_matrix("`LL'")))

    * replicate estimates of the two slopes, from the Python loop
    local nrep = 0
    frame create `draws'
    frame `draws' {
        quietly import delimited using "$root/output/tables/replicate_draws_two.csv", clear varnames(1) asdouble
        quietly keep if profile == "`profile'" & abs(lambda_pre - (`lam_pre')) < 1e-6 & abs(lambda_post - (`lam_post')) < 1e-6
        quietly count
        local nrep = r(N)
        if `nrep' >= 2 {
            quietly gen double diff = b_post - b_pre
            quietly summarize b_pre
            local vrep_pre = r(Var)
            quietly summarize b_post
            local vrep_post = r(Var)
            quietly summarize diff
            local vrep_diff = r(Var)
        }
    }
    frame drop `draws'
    if `nrep' < 2 {
        display as error "output/tables/replicate_draws_two.csv has no replicate estimates for `profile' at lambdas `lam_pre' and `lam_post': run the replicates mode of 19_age_profiles.py and 20_strength.py"
        exit 601
    }

    matrix `one' = (1)
    foreach x in pre post diff {
        matrix `R' = J(1, `k', 0)
        if "`x'" == "pre"  matrix `R'[1, 1] = 1
        if "`x'" == "post" matrix `R'[1, 2] = 1
        if "`x'" == "diff" {
            matrix `R'[1, 1] = -1
            matrix `R'[1, 2] = 1
        }
        rubin_contrast `B' `V' `R'
        local b_`x'  = r(b)
        local se_`x' = r(se)
        matrix `D'  = `B'*`R''
        matrix `Vr' = J(5, 1, `vrep_`x'')
        rubin_contrast `D' `Vr' `one'
        local serep_`x' = r(se)
        local dfrep_`x' = r(df)
        local lorep_`x' = r(lo)
        local hirep_`x' = r(hi)
        local prep_`x'  = r(p)
    }

    if "`check'" == "check" {
        confirm variable rw1
        forvalues r = 1/$rep_check {
            quietly probit stock_participation A_pre2008 A_post2008 `terms' $controls_part ///
                if implicate == 1 & rw`r' > 0 [pw=rw`r']
            return scalar check_pre_`r'  = _b[A_pre2008]
            return scalar check_post_`r' = _b[A_post2008]
        }
    }
    foreach x in pre post diff {
        foreach f in b se serep dfrep lorep hirep prep {
            return scalar `f'_`x' = ``f'_`x''
        }
    }
    return scalar ll   = `llmean'
    return scalar k    = `K'[1, 1]
    return scalar q    = `q'
    return scalar nrep = `nrep'
    return matrix B = `B'
    return matrix V = `V'
end
