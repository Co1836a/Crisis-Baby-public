* Step 1.4: standard errors from the Fed's replicate weights, and clustered ones.
* Standard errors of each main coefficient, three ways, always over the five implicates:
*   model      Rubin's rules with the robust (sandwich) variance of each implicate, as in Steps 1.1 to 1.7
*   cluster    the same, clustered by wave x five-year birth cohort (year*1000 + 5*floor((year - age)/5)), the
*              thesis definition (archive: RA8_ClusteredSE.do); probit specs only
*   replicate  the Fed's recipe (code/lib/replicate.py): V_rep, the variance (divisor R - 1) of the estimates on
*              implicate 1 with each of the 999 replicate weights WT1Br x MMr, plus (1 + 1/5) times the variance
*              of the five full-sample estimates; Rubin's degrees of freedom with V_rep as the within part
* The 999 replicate fits are the Python loop (17_replicate_se.py replicates -> output/tables/replicate_draws.csv);
* this script re-estimates the first rep_check of them for every spec as its check (columns check_r#).
* Specs: participation, taxable and retirement participation in each sample at the lambda that sample chooses;
* participation before and after 2008 at the pooled lambda (common); the risky share of participants (regress),
* of all households (fracreg probit) and risk tolerance (oprobit), pooled.
* In:  $derived/scf_analysis.dta; output/tables/lambda_choice.csv, replicate_draws.csv;
*      data/raw/scf/replicate_weights/ (pYY_rw1.dta; 2001: scf2001rw1s.dta; names in upper case in 1989-2016
*      except 2001, and the household is XX1 in 1989)
* Out: output/tables/replicate_se.csv   spec, lambda, b, se_model, se_cluster, se_rep, v_rep, between, df_rep,
*        lo_rep, hi_rep (95% interval), n_imp1, n_clusters (implicate 1), n_rep, check_r1 ... (Stata's own
*        replicate estimates)
* Python twin and check: code/02_analysis/17_replicate_se.py (python, compare, table).
set varabbrev off

* --- the first rep_check replicate weights, for the check
local K = $rep_check
tempfile rw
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

use_analysis
confirm variable wgt_norm risktol
gen double cluster_id = year*1000 + 5*floor((year - age)/5)
merge m:1 year yy1 using `rw', keep(master match)
assert _merge == 3 if implicate == 1
drop _merge

local specs ""
foreach o in participation taxable retirement {
    foreach s in pooled pre post {
        local specs "`specs' `o'_`s'"
    }
}
local specs "`specs' participation_pre_common participation_post_common risky_share_pooled share_all_pooled risk_tolerance_pooled"

local checks ""
forvalues r = 1/`K' {
    local checks "`checks' check_r`r'"
}
tempname results B V Vr R M b se se_c bt vrep se_r df_r lo_r hi_r
postfile `results' str32 spec double(lambda b se_model se_cluster se_rep v_rep between df_rep lo_rep hi_rep ///
    n_imp1 n_clusters n_rep `checks') using "$derived/replicate_se.dta", replace

foreach spec of local specs {
    * outcome, sample and lambda of the spec
    local common = strpos("`spec'", "_common") > 0
    local base : subinstr local spec "_common" ""
    local s = substr("`base'", strrpos("`base'", "_") + 1, .)
    local o = substr("`base'", 1, strrpos("`base'", "_") - 1)
    local cmd "probit"
    local depvar "`o'_participation"
    if "`o'" == "participation"  local depvar "stock_participation"
    if "`o'" == "risky_share"    local cmd "regress"
    if "`o'" == "share_all"      local cmd "fracreg probit"
    if "`o'" == "risk_tolerance" local cmd "oprobit"
    if inlist("`o'", "risky_share", "share_all") local depvar "risky_share"
    if "`o'" == "risk_tolerance" local depvar "risktol"
    local cond "1"
    if "`s'" == "pre"  local cond "year < $post_start"
    if "`s'" == "post" local cond "year >= $post_start"
    if "`o'" == "risky_share" local cond "`cond' & stock_participation == 1"
    if `common' lambda_choice participation pooled
    else        lambda_choice `o' `s'
    local lam = r(lambda)
    lambda_index `lam'
    local A "`r(A)'"
    matrix `R' = (1)

    * model and clustered standard errors
    fit5 `depvar', regressors(`A') controls($controls_part) cond(`cond') cmd(`cmd') wvar(wgt_norm)
    matrix `B' = r(B)
    matrix `V' = r(V)
    matrix `M' = r(N)
    local n1 = `M'[1, 1]
    rubin_contrast `B' `V' `R'
    scalar `b'  = r(b)
    scalar `se' = r(se)
    mata: st_numscalar("`bt'", variance(st_matrix("`B'")))
    scalar `se_c' = .
    local nclu = .
    if "`cmd'" == "probit" {
        fit5 `depvar', regressors(`A') controls($controls_part) cond(`cond') cmd(`cmd') wvar(wgt_norm) vce(cluster cluster_id)
        matrix `V' = r(V)
        rubin_contrast `B' `V' `R'
        scalar `se_c' = r(se)
        quietly tabulate cluster_id if implicate == 1 & (`cond')
        local nclu = r(r)
    }

    * replicate standard error, from the Python loop
    tempname draws
    frame create `draws'
    frame `draws' {
        quietly import delimited using "$root/output/tables/replicate_draws.csv", clear varnames(1) asdouble
        quietly keep if spec == "`spec'"
        quietly count
        local nrep = r(N)
        quietly summarize estimate
        scalar `vrep' = r(Var)
    }
    frame drop `draws'
    if `nrep' < 2 {
        display as error "output/tables/replicate_draws.csv has no replicate estimates for `spec': run 17_replicate_se.py replicates"
        exit 601
    }
    matrix `Vr' = J(5, 1, scalar(`vrep'))
    rubin_contrast `B' `Vr' `R'
    scalar `se_r' = r(se)
    scalar `df_r' = r(df)
    scalar `lo_r' = r(lo)
    scalar `hi_r' = r(hi)

    * the check: the first K replicates, re-estimated here
    local cvals ""
    forvalues r = 1/`K' {
        quietly `cmd' `depvar' `A' $controls_part if implicate == 1 & (`cond') & rw`r' > 0 [pw=rw`r']
        tempname c`r'
        scalar `c`r'' = _b[`A']
        local cvals "`cvals' (`c`r'')"
    }
    post `results' ("`spec'") (`lam') (`b') (`se') (`se_c') (`se_r') (`vrep') (`bt') (`df_r') (`lo_r') (`hi_r') ///
        (`n1') (`nclu') (`nrep') `cvals'
    display as text %-28s "`spec'" " lambda " %5.1f `lam' "  beta " %8.3f `b' "  s.e. model " %6.3f `se' ///
        "  clustered " %6.3f `se_c' "  replicate " %6.3f `se_r'
}
postclose `results'

use "$derived/replicate_se.dta", clear
export delimited using "$root/output/tables/replicate_se.csv", replace
display as result "Step 1.4: written to output/tables/replicate_se.csv"
