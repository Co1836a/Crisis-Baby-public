* Step 2.1: period-specific age profiles against the common profile.
* The two-period model (twoperiod_fit in code/lib/estimate.do): one participation probit on the pooled sample
* with a slope on the experienced return before 2008 and another after, common control coefficients and year
* effects, and an age profile that is
*   common   the same age dummies in both periods
*   tilt     the same dummies plus a linear tilt in age after 2008
*   period   separate age dummies after 2008 (period-specific profiles)
*   split    two separate probits, as in Phase 1: every coefficient differs by period
* each at three settings of lambda (column lambdas):
*   common   the choice of the pooled sample in both periods: the two slopes are then in the same units
*   periods  each period at the lambda its own subsample chooses: the same pair in every model
*   own      the pair the model itself chooses (rows two_<profile> of output/tables/lambda_choice.csv, written by
*            19_age_profiles.py search; split: the same as periods)
* Standard errors: se, Rubin's rules with the robust variance of each implicate; se_rep, the replicate recipe of
* Step 1.4 (the main ones), with its degrees of freedom, 95% interval and p-value. The replicate fits are the
* Python loop (19_age_profiles.py replicates; for split, the specs of 17_replicate_se.py); this script
* re-estimates the first rep_check of them for every two-period row as its check (stats check_pre_r#,
* check_post_r#).
* Other stats: ll_mean5 (log-likelihood, mean of the five implicates, weights averaging one; split: the sum of
* the two subsamples), k (parameters), tilt (the tilt coefficient, per ten years of age), shift_F (period model:
* D1 test that every post-2008 age dummy is zero, with df1, df2 and p; robust variances).
* In:  $derived/scf_analysis.dta; output/tables/lambda_choice.csv, replicate_draws_two.csv, replicate_draws.csv;
*      data/raw/scf/replicate_weights/
* Out: output/tables/age_profiles.csv   model, lambdas, stat, lambda_pre, lambda_post, est, se, se_rep, df_rep,
*        lo_rep, hi_rep, p_rep, df1, df2, p
* Python twin and check: code/02_analysis/19_age_profiles.py (python, compare, table).
set varabbrev off

use_analysis
confirm variable wgt_norm
replicate_check_weights

tempname results B V R one Bpre Bpost Vpre Vpost D VD Vr M s_ll draws
postfile `results' str8 model str8 lambdas str16 stat double(lambda_pre lambda_post est se se_rep df_rep lo_rep ///
    hi_rep p_rep df1 df2 p) using "$derived/age_profiles.dta", replace
matrix `one' = (1)

foreach which in common periods own {
    * --- the three two-period models
    foreach model in common tilt period {
        if "`which'" == "common" {
            lambda_choice participation pooled
            local lp = r(lambda)
            local lq = r(lambda)
        }
        else {
            local source "two_`model'"
            if "`which'" == "periods" local source "participation"
            lambda_choice `source' pre
            local lp = r(lambda)
            lambda_choice `source' post
            local lq = r(lambda)
        }
        twoperiod_fit `model' `lp' `lq' check
        foreach x in pre post diff {
            foreach f in b se serep dfrep lorep hirep prep {
                local `f'_`x' = r(`f'_`x')
            }
        }
        local ll = r(ll)
        local k  = r(k)
        local q  = r(q)
        forvalues r = 1/$rep_check {
            local cpre`r'  = r(check_pre_`r')
            local cpost`r' = r(check_post_`r')
        }
        matrix `B' = r(B)
        matrix `V' = r(V)
        foreach x in pre post diff {
            local stat "b_`x'"
            if "`x'" == "diff" local stat "diff"
            post `results' ("`model'") ("`which'") ("`stat'") (`lp') (`lq') (`b_`x'') (`se_`x'') (`serep_`x'') ///
                (`dfrep_`x'') (`lorep_`x'') (`hirep_`x'') (`prep_`x'') (.) (.) (.)
        }
        post `results' ("`model'") ("`which'") ("ll_mean5") (`lp') (`lq') (`ll') (.) (.) (.) (.) (.) (.) (.) (.) (.)
        post `results' ("`model'") ("`which'") ("k") (`lp') (`lq') (`k') (.) (.) (.) (.) (.) (.) (.) (.) (.)
        forvalues r = 1/$rep_check {
            post `results' ("`model'") ("`which'") ("check_pre_r`r'") (`lp') (`lq') (`cpre`r'') (.) (.) (.) (.) (.) (.) (.) (.) (.)
            post `results' ("`model'") ("`which'") ("check_post_r`r'") (`lp') (`lq') (`cpost`r'') (.) (.) (.) (.) (.) (.) (.) (.) (.)
        }
        if "`model'" == "tilt" {
            matrix `R' = (0, 0, 1)
            rubin_contrast `B' `V' `R'
            post `results' ("`model'") ("`which'") ("tilt") (`lp') (`lq') (r(b)) (r(se)) (.) (.) (.) (.) (.) (.) (.) (.)
        }
        if "`model'" == "period" {
            matrix `R' = (J(`q', 2, 0), I(`q'))
            rubin_contrast `B' `V' `R'
            post `results' ("`model'") ("`which'") ("shift_F") (`lp') (`lq') (r(F)) (.) (.) (.) (.) (.) (.) ///
                (r(df1)) (r(df2)) (r(pF))
        }
        display as text %-8s "`model'" %-8s "`which'" " lambda " %4.1f `lp' " and " %4.1f `lq' ":  before " %7.3f `b_pre' ///
            " (" %5.3f `serep_pre' ")  after " %7.3f `b_post' " (" %5.3f `serep_post' ")  difference " %7.3f `b_diff' ///
            " (" %5.3f `serep_diff' ")"
    }

    * --- split: the two subsamples of Phase 1 (replicate estimates: the specs of Step 1.4)
    if "`which'" == "common" {
        lambda_choice participation pooled
        local lp = r(lambda)
        local lq = r(lambda)
        local suffix "_common"
    }
    else {
        lambda_choice participation pre
        local lp = r(lambda)
        lambda_choice participation post
        local lq = r(lambda)
        local suffix ""
    }
    local ll = 0
    local k  = 0
    foreach s in pre post {
        local lam = `lp'
        local where "year < $post_start"
        if "`s'" == "post" {
            local lam = `lq'
            local where "year >= $post_start"
        }
        lambda_index `lam'
        local A "`r(A)'"
        fit5 stock_participation, regressors(`A') controls($controls_part) cond(`where') wvar(wgt_norm)
        matrix `B`s'' = r(B)
        matrix `V`s'' = r(V)
        matrix `M' = r(ll)
        mata: st_numscalar("`s_ll'", mean(st_matrix("`M'")))
        local ll = `ll' + scalar(`s_ll')
        matrix `M' = r(K)
        local k = `k' + `M'[1, 1]
    }
    frame create `draws'
    frame `draws' {
        quietly import delimited using "$root/output/tables/replicate_draws.csv", clear varnames(1) asdouble
        quietly keep if inlist(spec, "participation_pre`suffix'", "participation_post`suffix'")
        quietly gen str4 period = cond(spec == "participation_pre`suffix'", "pre", "post")
        keep r period estimate
        quietly reshape wide estimate, i(r) j(period) string
        quietly count if !missing(estimatepre, estimatepost)
        local nrep = r(N)
        quietly gen double diff = estimatepost - estimatepre
        quietly summarize estimatepre
        local vrep_pre = r(Var)
        quietly summarize estimatepost
        local vrep_post = r(Var)
        quietly summarize diff
        local vrep_diff = r(Var)
    }
    frame drop `draws'
    if `nrep' < 2 {
        display as error "output/tables/replicate_draws.csv has no replicate estimates for participation_pre`suffix' and participation_post`suffix'"
        exit 601
    }
    foreach x in pre post diff {
        if "`x'" == "diff" {
            matrix `D'  = `Bpost' - `Bpre'
            matrix `VD' = `Vpost' + `Vpre'
        }
        else {
            matrix `D'  = `B`x''
            matrix `VD' = `V`x''
        }
        rubin_contrast `D' `VD' `one'
        local b  = r(b)
        local se = r(se)
        matrix `Vr' = J(5, 1, `vrep_`x'')
        rubin_contrast `D' `Vr' `one'
        local stat "b_`x'"
        if "`x'" == "diff" local stat "diff"
        post `results' ("split") ("`which'") ("`stat'") (`lp') (`lq') (`b') (`se') (r(se)) (r(df)) (r(lo)) (r(hi)) ///
            (r(p)) (.) (.) (.)
    }
    post `results' ("split") ("`which'") ("ll_mean5") (`lp') (`lq') (`ll') (.) (.) (.) (.) (.) (.) (.) (.) (.)
    post `results' ("split") ("`which'") ("k") (`lp') (`lq') (`k') (.) (.) (.) (.) (.) (.) (.) (.) (.)
    display as text "split   `which': done"
}
postclose `results'

use "$derived/age_profiles.dta", clear
export delimited using "$root/output/tables/age_profiles.csv", replace
display as result "Step 2.1: written to output/tables/age_profiles.csv"
