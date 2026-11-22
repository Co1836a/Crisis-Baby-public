* Step 1.2: log-likelihoods on normalised weights (thesis Table 10 and the split LR statistic).
* In:  $derived/scf_analysis.dta (with wgt_norm), $derived/experience_forms.dta (main build)
*      output/tables/lambda_choice.csv   the best parameter of each weighting form (10_lambda_search.py)
* Out: output/tables/likelihoods.csv
*        table = forms:     sample, form, param, b, se (Rubin), ll_imp1, ll_mean5, n_imp1, k (parameters)
*        table = split_lr:  ll_imp1 and ll_mean5 hold 2 x (before 2008 + after 2008 - pooled), power form;
*                           k is the difference in the number of parameters
* Weights: wgt_norm, the SCF weight divided by its mean on the pooled sample of implicate 1, the same numbers
*   in every sample. Log-likelihoods are then on the scale of one dataset of N households and differences
*   between models are in log points. (The thesis used population-scale weights: about 4,300 times larger.)
* Forms: power, exponential and hyperbolic weights, each at its own best parameter under the rule in force.
*   Under lambda_rule = thesis that is the parameter best on implicate 1, also for the power form, because
*   that is how the thesis chose it; the comparison would not be fair with one form fixed at an old value.
* ll_mean5 is the mean over the five implicates, which is on the scale of one dataset; their sum is not.
* Python twin and check: code/02_analysis/12_likelihoods.py (python, compare, table).
set varabbrev off

use_analysis
confirm variable wgt_norm

local pooled "1"
local pre    "year < $post_start"
local post   "year >= $post_start"

tempname results b se llmean lrmean
postfile `results' str12 table str8 sample str8 form double(param b se ll_imp1 ll_mean5 n_imp1 k) ///
    using "$derived/likelihoods.dta", replace

foreach s in pooled pre post {
    foreach form in power exp hyp {
        lambda_choice participation `s' `form' searched
        local par = r(lambda)
        form_column `form' `par'
        local col "`r(col)'"
        fit5 stock_participation, regressors(`col') controls($controls_part) cond(``s'') wvar(wgt_norm)
        matrix B  = r(B)
        matrix V  = r(V)
        matrix LL = r(ll)
        matrix N  = r(N)
        matrix K  = r(K)
        matrix R  = (1)
        rubin_contrast B V R
        scalar `b'  = r(b)
        scalar `se' = r(se)
        mata: st_numscalar("`llmean'", mean(st_matrix("LL")))
        post `results' ("forms") ("`s'") ("`form'") (`par') (`b') (`se') (LL[1, 1]) (`llmean') (N[1, 1]) (K[1, 1])
        display as text %-8s "`s'" %-7s "`form'" " parameter " %6.3f `par' "  (`col')  beta " %8.3f `b' " (" %6.3f `se' ")" ///
            "  log-likelihood, implicate 1 " %12.3f LL[1, 1] "  mean of five " %12.3f `llmean'
        if "`form'" == "power" {
            matrix LL_`s' = LL
            local k_`s' = K[1, 1]
        }
    }
}
matrix LR = 2*(LL_pre + LL_post - LL_pooled)
mata: st_numscalar("`lrmean'", mean(st_matrix("LR")))
post `results' ("split_lr") ("all") ("power") (.) (.) (.) (LR[1, 1]) (`lrmean') (.) (`k_pre' + `k_post' - `k_pooled')
display as text "Split statistic: implicate 1 " %9.3f LR[1, 1] "  mean of five " %9.3f `lrmean' ///
    "  extra parameters " `k_pre' + `k_post' - `k_pooled'
postclose `results'

use "$derived/likelihoods.dta", clear
export delimited using "$root/output/tables/likelihoods.csv", replace
display as result "Step 1.2 likelihoods: written to output/tables/likelihoods.csv"
