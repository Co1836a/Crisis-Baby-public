* Step 2.2: is the experience effect weaker after 2008, holding the shape of memory fixed?
* Panel fixed. The two-period model of Step 2.1 (twoperiod_fit in code/lib/estimate.do; common and
*   period-specific age profiles) with the same lambda in both periods: the lambda the pooled sample chooses
*   (item pooled), then each of fixed_lambdas in config/config.do (items fixed1, fixed2, ...; one equal to the
*   pooled choice is left out). At one lambda the two slopes are in the same units; the test of equal strength
*   is the test that their difference (stat diff, after less before) is zero: se, Rubin's rules with robust
*   variances; se_rep, df_rep, the 95% interval and p_rep from the replicate recipe of Step 1.4 (the main ones).
* Panel standardised. With a different lambda in each period the slopes are in different units, so the periods
*   are compared by the standardised effect: the average marginal effect of the experienced return (margins)
*   times the gap between its 90th and 10th percentiles in the period's sample,
*     delta   = ame x spread     spread   = p90 - p10 of A (the plan's definition)
*     delta_w = ame x spread_w   spread_w = p90 - p10 of A less its weighted mean in the survey wave
*   in the two subsamples of Phase 1, each at the lambda it chooses (item own) and at the pooled choice (item
*   common). Percentiles are weighted (_pctile). The spread is treated as a known scale: the variance of delta is
*   the squared spread times that of the average marginal effect; for the replicate recipe the spread is that
*   of implicate 1. The replicate fits are the Python loop (20_strength.py replicates ->
*   output/tables/replicate_draws_ame.csv); the first rep_check are re-estimated here (stats check_ame_<s>_r#).
* Panel bootstrap. For every draw of the Step 1.4 bootstrap (the lambda searched in each draw), the standardised
*   effect rebuilt as coefficient x ratio x spread, ratio (= ame/coefficient) and spread from the full sample at
*   the lambda the draw chose (output/tables/strength_grid.csv, from 20_strength.py grid): percentiles 2.5 and
*   97.5 by period and of the difference, and the share of draws in which the effect is smaller after 2008.
* In:  $derived/scf_analysis.dta; output/tables/lambda_choice.csv, replicate_draws_two.csv,
*      replicate_draws_ame.csv, strength_grid.csv, bootstrap_draws.csv; data/raw/scf/replicate_weights/
* Out: output/tables/strength.csv   panel, model, item, stat, lambda, est, se, se_rep, df_rep, lo_rep, hi_rep, p_rep
* Python twin and check: code/02_analysis/20_strength.py (python, compare, table).
set varabbrev off

use_analysis
confirm variable wgt_norm
replicate_check_weights

tempname results one M a v D VD Vr draws
tempname AME_pre AME_post VAR_pre VAR_post SP_pre SP_post SW_pre SW_post
postfile `results' str12 panel str8 model str8 item str32 stat double(lambda est se se_rep df_rep lo_rep hi_rep ///
    p_rep) using "$derived/strength.dta", replace
matrix `one' = (1)

* --- panel fixed: the same lambda in both periods
lambda_choice participation pooled
local pooled = r(lambda)
local lams  "`pooled'"
local items "pooled"
local i = 0
foreach lam of global fixed_lambdas {
    local ++i
    if abs(`lam' - (`pooled')) > 1e-9 {
        local lams  "`lams' `lam'"
        local items "`items' fixed`i'"
    }
}
local n : word count `lams'
forvalues j = 1/`n' {
    local lam  : word `j' of `lams'
    local item : word `j' of `items'
    foreach model in common period {
        twoperiod_fit `model' `lam' `lam'
        foreach x in pre post diff {
            foreach f in b se serep dfrep lorep hirep prep {
                local `f'_`x' = r(`f'_`x')
            }
        }
        foreach x in pre post diff {
            local stat "b_`x'"
            if "`x'" == "diff" local stat "diff"
            post `results' ("fixed") ("`model'") ("`item'") ("`stat'") (`lam') (`b_`x'') (`se_`x'') (`serep_`x'') ///
                (`dfrep_`x'') (`lorep_`x'') (`hirep_`x'') (`prep_`x'')
        }
        display as text "fixed lambda " %4.1f `lam' ", " %-7s "`model'" ": difference " %7.3f `b_diff' " (" %5.3f `serep_diff' ///
            "), p = " %5.3f `prep_diff'
    }
}

* --- panel standardised: the two subsamples
gen double A_within = .
foreach item in own common {
    foreach s in pre post {
        if "`item'" == "own" lambda_choice participation `s'
        else                 lambda_choice participation pooled
        local lam_`s' = r(lambda)
        lambda_index `lam_`s''
        local A "`r(A)'"
        local where "year < $post_start"
        if "`s'" == "post" local where "year >= $post_start"
        foreach name in AME VAR SP SW {
            matrix ``name'_`s'' = J(5, 1, .)
        }
        forvalues m = 1/5 {
            quietly probit stock_participation `A' $controls_part if implicate == `m' & (`where') [pw=wgt_norm], vce(robust)
            quietly margins, dydx(`A')
            matrix `M' = r(b)
            matrix `AME_`s''[`m', 1] = `M'[1, 1]
            matrix `M' = r(V)
            matrix `VAR_`s''[`m', 1] = `M'[1, 1]
            _pctile `A' if implicate == `m' & (`where') [pw=wgt_norm], p(10 90)
            matrix `SP_`s''[`m', 1] = r(r2) - r(r1)
            quietly replace A_within = .
            foreach y of global waves {
                quietly summarize `A' if implicate == `m' & (`where') & year == `y' [aw=wgt_norm]
                if r(N) > 0 quietly replace A_within = `A' - r(mean) if implicate == `m' & (`where') & year == `y'
            }
            _pctile A_within if implicate == `m' & (`where') [pw=wgt_norm], p(10 90)
            matrix `SW_`s''[`m', 1] = r(r2) - r(r1)
        }
        * the check: the average marginal effect with each of the first replicate weights
        forvalues r = 1/$rep_check {
            quietly probit stock_participation `A' $controls_part if implicate == 1 & (`where') & rw`r' > 0 [pw=rw`r']
            quietly margins, dydx(`A')
            matrix `M' = r(b)
            post `results' ("standardised") ("split") ("`item'") ("check_ame_`s'_r`r'") (`lam_`s'') (`M'[1, 1]) (.) (.) (.) (.) (.) (.)
        }
        local sp1_`s' = `SP_`s''[1, 1]
        local sw1_`s' = `SW_`s''[1, 1]
    }
    * replicate estimates of the average marginal effects, from the Python loop
    frame create `draws'
    frame `draws' {
        quietly import delimited using "$root/output/tables/replicate_draws_ame.csv", clear varnames(1) asdouble
        quietly keep if (sample == "pre" & abs(lambda - (`lam_pre')) < 1e-6) | (sample == "post" & abs(lambda - (`lam_post')) < 1e-6)
        keep sample r ame
        quietly reshape wide ame, i(r) j(sample) string
        quietly count if !missing(amepre, amepost)
        local nrep = r(N)
        quietly gen double d_delta   = amepost*`sp1_post' - amepre*`sp1_pre'
        quietly gen double d_delta_w = amepost*`sw1_post' - amepre*`sw1_pre'
        foreach s in pre post {
            quietly summarize ame`s'
            local vrep_`s' = r(Var)
        }
        foreach name in delta delta_w {
            quietly summarize d_`name'
            local vrep_`name' = r(Var)
        }
    }
    frame drop `draws'
    if `nrep' < 2 {
        display as error "output/tables/replicate_draws_ame.csv has no replicate estimates at lambdas `lam_pre' and `lam_post': run 20_strength.py replicates"
        exit 601
    }
    foreach s in pre post {
        * average marginal effect
        rubin_contrast `AME_`s'' `VAR_`s'' `one'
        local b  = r(b)
        local se = r(se)
        matrix `Vr' = J(5, 1, `vrep_`s'')
        rubin_contrast `AME_`s'' `Vr' `one'
        post `results' ("standardised") ("split") ("`item'") ("ame_`s'") (`lam_`s'') (`b') (`se') (r(se)) (r(df)) (r(lo)) (r(hi)) (r(p))
        * the two spreads and the two standardised effects
        foreach name in delta delta_w {
            local S "SP"
            local sp1 = `sp1_`s''
            local spread "spread"
            if "`name'" == "delta_w" {
                local S "SW"
                local sp1 = `sw1_`s''
                local spread "spread_w"
            }
            mata: st_numscalar("`a'", mean(st_matrix("``S'_`s''")))
            post `results' ("standardised") ("split") ("`item'") ("`spread'_`s'") (`lam_`s'') (scalar(`a')) (.) (.) (.) (.) (.) (.)
            matrix `D'  = hadamard(`AME_`s'', ``S'_`s'')
            matrix `VD' = hadamard(`VAR_`s'', hadamard(``S'_`s'', ``S'_`s''))
            rubin_contrast `D' `VD' `one'
            local b  = r(b)
            local se = r(se)
            matrix `Vr' = J(5, 1, `vrep_`s''*(`sp1')^2)
            rubin_contrast `D' `Vr' `one'
            post `results' ("standardised") ("split") ("`item'") ("`name'_`s'") (`lam_`s'') (`b') (`se') (r(se)) (r(df)) (r(lo)) (r(hi)) (r(p))
        }
    }
    foreach name in delta delta_w {
        local S "SP"
        if "`name'" == "delta_w" local S "SW"
        matrix `D'  = hadamard(`AME_post', ``S'_post') - hadamard(`AME_pre', ``S'_pre')
        matrix `VD' = hadamard(`VAR_post', hadamard(``S'_post', ``S'_post')) + hadamard(`VAR_pre', hadamard(``S'_pre', ``S'_pre'))
        rubin_contrast `D' `VD' `one'
        local b  = r(b)
        local se = r(se)
        matrix `Vr' = J(5, 1, `vrep_`name'')
        rubin_contrast `D' `Vr' `one'
        post `results' ("standardised") ("split") ("`item'") ("`name'_diff") (.) (`b') (`se') (r(se)) (r(df)) (r(lo)) (r(hi)) (r(p))
    }
    display as text "standardised effect, `item' lambda: done"
}

* --- panel bootstrap: the lambda searched in every draw
tempfile grid
import delimited using "$root/output/tables/strength_grid.csv", clear varnames(1) asdouble
local tag = tag[1]
gen int lam10 = round(lambda*10)
keep sample lam10 ratio spread spread_w
save `grid'
import delimited using "$root/output/tables/bootstrap_draws.csv", clear varnames(1) asdouble
if tag[1] != "`tag'" {
    display as error "bootstrap_draws.csv (`=tag[1]') and strength_grid.csv (`tag') are from different specifications: rerun them"
    exit 459
}
keep if inlist(sample, "pre", "post")
gen int lam10 = round(lam_sum5*10)
merge m:1 sample lam10 using `grid', keep(master match)
assert _merge == 3
gen double delta   = beta_chosen*ratio*spread
gen double delta_w = beta_chosen*ratio*spread_w
keep draw sample delta delta_w
reshape wide delta delta_w, i(draw) j(sample) string
foreach name in delta delta_w {
    foreach s in pre post {
        _pctile `name'`s', p(2.5 97.5)
        post `results' ("bootstrap") ("split") ("search") ("`name'_`s'_p2.5") (.) (r(r1)) (.) (.) (.) (.) (.) (.)
        post `results' ("bootstrap") ("split") ("search") ("`name'_`s'_p97.5") (.) (r(r2)) (.) (.) (.) (.) (.) (.)
    }
    gen double d_`name' = `name'post - `name'pre
    _pctile d_`name', p(2.5 97.5)
    post `results' ("bootstrap") ("split") ("search") ("`name'_diff_p2.5") (.) (r(r1)) (.) (.) (.) (.) (.) (.)
    post `results' ("bootstrap") ("split") ("search") ("`name'_diff_p97.5") (.) (r(r2)) (.) (.) (.) (.) (.) (.)
    quietly count if !missing(d_`name')
    local n = r(N)
    quietly count if d_`name' < 0
    post `results' ("bootstrap") ("split") ("search") ("`name'_diff_share_below_0") (.) (r(N)/`n') (.) (.) (.) (.) (.) (.)
}
quietly count
post `results' ("bootstrap") ("split") ("search") ("draws") (.) (r(N)) (.) (.) (.) (.) (.) (.)
postclose `results'

use "$derived/strength.dta", clear
export delimited using "$root/output/tables/strength.csv", replace
display as result "Step 2.2: written to output/tables/strength.csv"
