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
