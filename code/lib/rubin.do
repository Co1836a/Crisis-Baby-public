* rubin_scalar B V
*   Combines one coefficient across implicates with Rubin's (1987) rules.
*   B and V are M x 1 matrices of estimates and of their variances, one row per implicate.
*   Total variance = mean within-implicate variance + (1 + 1/M) * between-implicate variance.
*   Returns r(b), r(se), r(t), r(within), r(between), r(M).
capture program drop rubin_scalar
program define rubin_scalar, rclass
    args B V
    tempname b w bt m
    mata: st_numscalar("`b'",  mean(st_matrix("`B'")))
    mata: st_numscalar("`w'",  mean(st_matrix("`V'")))
    mata: st_numscalar("`bt'", variance(st_matrix("`B'")))
    mata: st_numscalar("`m'",  rows(st_matrix("`B'")))
    return scalar M       = `m'
    return scalar within  = `w'
    return scalar between = `bt'
    return scalar b       = `b'
    return scalar se      = sqrt(`w' + (1 + 1/`m')*`bt')
    return scalar t       = `b'/sqrt(`w' + (1 + 1/`m')*`bt')
end

* rubin_contrast B V R
*   Tests and combines linear combinations R b of coefficients across implicates.
*     B  M x k   coefficients, one row per implicate
*     V  M*k x k their covariance matrices, stacked: rows (m-1)*k+1 to m*k hold implicate m
*     R  q x k   the combinations
*   Joint test of R b = 0: D1 of Li, Raghunathan and Rubin (1991),
*       D1 = Qbar' Ubar^-1 Qbar / (q (1 + r1)),   r1 = (1 + 1/M) tr(Bq Ubar^-1) / q,
*   with Ubar the mean within-implicate covariance of R b and Bq its between-implicate covariance, compared
*   with F(q, df2); df2 as in Stata's mi test. Returns r(F) r(df1) r(df2) r(pF) r(r1), and for comparison the
*   Wald chi-squared on the first implicate alone, r(chi2_imp1) r(p_imp1).
*   If q = 1 it also returns Rubin's rules for the combination: r(b) r(se) r(t) r(df) r(p) r(lo) r(hi)
*   (95% interval from the t distribution with Rubin's degrees of freedom). Then F = t^2 and df2 = df.
*   Python twin: rubin_wald and rubin_scalar in code/lib/rubin.py. Known-truth test: tests/stata/test_rubin.do.
capture mata: mata drop rubin_contrast_work()
mata:
void rubin_contrast_work(string scalar bname, string scalar vname, string scalar rname)
{
    real matrix    B, V, R, Q, U, Ubar, Bq, dev, Um, Uinv
    real rowvector qbar
    real scalar    M, k, q, m, r1, D, t, df2, w, bt, tot, r, df, crit, x, tstat

    B = st_matrix(bname)
    V = st_matrix(vname)
    R = st_matrix(rname)
    M = rows(B)
    k = cols(B)
    q = rows(R)
    if (cols(R) != k | rows(V) != M*k | cols(V) != k) _error(3200)
    Q    = B*R'
    U    = J(M*q, q, .)
    Ubar = J(q, q, 0)
    for (m = 1; m <= M; m++) {
        Um = R*V[|(m - 1)*k + 1, 1 \ m*k, k|]*R'
        Um = (Um + Um')/2
        U[|(m - 1)*q + 1, 1 \ m*q, q|] = Um
        Ubar = Ubar + Um/M
    }
    qbar = mean(Q)
    dev  = Q :- qbar
    Bq   = cross(dev, dev)/(M - 1)
    Uinv = invsym(Ubar)
    r1   = (1 + 1/M)*trace(Bq*Uinv)/q
    D    = (qbar*Uinv*qbar')/(q*(1 + r1))
    t    = q*(M - 1)
    if (r1 == 0)    df2 = .
    else if (t > 4) df2 = 4 + (t - 4)*(1 + (1 - 2/t)/r1)^2
    else            df2 = t*(1 + 1/q)*(1 + 1/r1)^2/2
    st_rclear()
    st_numscalar("r(q)", q)
    st_numscalar("r(F)", D)
    st_numscalar("r(df1)", q)
    st_numscalar("r(df2)", df2)
    st_numscalar("r(pF)", (df2 >= . ? chi2tail(q, q*D) : Ftail(q, df2, D)))
    st_numscalar("r(r1)", r1)
    Um = U[|1, 1 \ q, q|]
    x  = Q[1, .]*invsym(Um)*Q[1, .]'
    st_numscalar("r(chi2_imp1)", x)
    st_numscalar("r(p_imp1)", chi2tail(q, x))
    if (q == 1) {
        w     = Ubar[1, 1]
        bt    = Bq[1, 1]
        tot   = w + (1 + 1/M)*bt
        r     = (1 + 1/M)*bt/w
        df    = (r == 0 ? . : (M - 1)*(1 + 1/r)^2)
        crit  = (df >= . ? invnormal(0.975) : invttail(df, 0.025))
        tstat = qbar[1]/sqrt(tot)
        st_numscalar("r(b)", qbar[1])
        st_numscalar("r(se)", sqrt(tot))
        st_numscalar("r(t)", tstat)
        st_numscalar("r(df)", df)
        st_numscalar("r(p)", (df >= . ? 2*normal(-abs(tstat)) : 2*ttail(df, abs(tstat))))
        st_numscalar("r(lo)", qbar[1] - crit*sqrt(tot))
        st_numscalar("r(hi)", qbar[1] + crit*sqrt(tot))
    }
}
end

capture program drop rubin_contrast
program define rubin_contrast, rclass
    args B V R
    mata: rubin_contrast_work("`B'", "`V'", "`R'")
    return add
end
