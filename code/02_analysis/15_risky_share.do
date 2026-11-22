* Step 1.6: the risky share without overstating it, and risk tolerance for the appendix.
* Pooled sample (thesis Table 2, columns 2 and 3). Three outcomes:
*   risky_share     equity over financial assets among stock-market participants, least squares. A selected
*                   sample: reported with its 95% interval, as a description
*   share_all       the same share for every household, zeros included, fractional probit (Papke and
*                   Wooldridge 1996), with its average marginal effect (in the units of the share)
*   risk_tolerance  risktol (X3014 on the scale of config/config.do), ordered probit
* Each at the lambda that its own search chooses (item chosen; lambda_choice, from
* code/02_analysis/10_lambda_search.py) and at the thesis lambda (item thesis), under the controls of the
* pension control in force (spec main) and, for the two thesis regressions, under the thesis controls
* (spec thesis_controls: holding of an account plan, and pct_liq_in_dc).
* In:  $derived/scf_analysis.dta (with wgt_norm); output/tables/lambda_choice.csv
* Out: output/tables/risky_share.csv   outcome, spec, item, lambda, b, se, lo, hi (Rubin's rules, robust
*        standard errors, 95% interval from the t distribution), ame, se_ame (share_all only), ll_mean5
*        (weights averaging one; least squares: the normal log-likelihood with the error variance at its
*        weighted estimate), n_imp1
* Python twin and check: code/02_analysis/15_risky_share.py (python, compare, table).
set varabbrev off

capture program drop post_share
program define post_share
    args results outcome spec item lambda
    tempname B V LL N AME VAME M R b se lo hi a sa llmean
    tempvar e
    lambda_index `lambda'
    local A "`r(A)'"
    if "`spec'" == "main" {
        participation_controls
        local controls "`r(controls)'"
    }
    else {
        participation_controls thesis
        local controls "`r(controls)' pct_liq_in_dc"
    }
    matrix `B'    = J(5, 1, .)
    matrix `V'    = J(5, 1, .)
    matrix `LL'   = J(5, 1, .)
    matrix `N'    = J(5, 1, .)
    matrix `AME'  = J(5, 1, .)
    matrix `VAME' = J(5, 1, .)
    forvalues m = 1/5 {
        if "`outcome'" == "risky_share" {
            quietly regress risky_share `A' `controls' if implicate == `m' & stock_participation == 1 ///
                [pw=wgt_norm], vce(robust)
            quietly predict double `e' if e(sample), residuals
            quietly replace `e' = `e'^2
            quietly summarize `e' if e(sample) [aw=wgt_norm]
            matrix `LL'[`m', 1] = -0.5*r(sum_w)*(ln(2*_pi*r(mean)) + 1)
            drop `e'
        }
        else if "`outcome'" == "share_all" {
            quietly fracreg probit risky_share `A' `controls' if implicate == `m' [pw=wgt_norm], vce(robust)
            matrix `LL'[`m', 1] = e(ll)
        }
        else if "`outcome'" == "risk_tolerance" {
            quietly oprobit risktol `A' `controls' if implicate == `m' [pw=wgt_norm], vce(robust)
            matrix `LL'[`m', 1] = e(ll)
        }
        else {
            display as error "post_share: unknown outcome `outcome'"
            exit 198
        }
        matrix `B'[`m', 1] = _b[`A']
        matrix `V'[`m', 1] = _se[`A']^2
        matrix `N'[`m', 1] = e(N)
        if "`outcome'" == "share_all" {
            quietly margins, dydx(`A')
            matrix `M' = r(b)
            matrix `AME'[`m', 1] = `M'[1, 1]
            matrix `M' = r(V)
            matrix `VAME'[`m', 1] = `M'[1, 1]
        }
    }
    matrix `R' = (1)
    rubin_contrast `B' `V' `R'
    scalar `b'  = r(b)
    scalar `se' = r(se)
    scalar `lo' = r(lo)
    scalar `hi' = r(hi)
    scalar `a'  = .
    scalar `sa' = .
    if "`outcome'" == "share_all" {
        rubin_contrast `AME' `VAME' `R'
        scalar `a'  = r(b)
        scalar `sa' = r(se)
    }
    mata: st_numscalar("`llmean'", mean(st_matrix("`LL'")))
    post `results' ("`outcome'") ("`spec'") ("`item'") (`lambda') (`b') (`se') (`lo') (`hi') (`a') (`sa') ///
        (`llmean') (`N'[1, 1])
    display as text %-16s "`outcome'" %-16s "`spec'" %-8s "`item'" " lambda " %5.1f `lambda' ///
        "  beta " %8.3f `b' " (" %6.3f `se' ")  [" %7.3f `lo' ", " %7.3f `hi' "]"
end

use_analysis
confirm variable wgt_norm risktol risky_share pct_liq_in_dc

tempname results
postfile `results' str16 outcome str16 spec str8 item double(lambda b se lo hi ame se_ame ll_mean5 n_imp1) ///
    using "$derived/risky_share.dta", replace

foreach o in risky_share share_all risk_tolerance {
    lambda_choice `o' pooled
    local lam_chosen = r(lambda)
    local lam_thesis "$thesis_lambda_share"
    if "`o'" == "risk_tolerance" local lam_thesis "$thesis_lambda_risk"
    local specs "main thesis_controls"
    if "`o'" == "share_all" local specs "main"
    foreach spec of local specs {
        post_share `results' `o' `spec' chosen `lam_chosen'
        post_share `results' `o' `spec' thesis `lam_thesis'
    }
}
postclose `results'

use "$derived/risky_share.dta", clear
export delimited using "$root/output/tables/risky_share.csv", replace
display as result "Step 1.6: written to output/tables/risky_share.csv"
