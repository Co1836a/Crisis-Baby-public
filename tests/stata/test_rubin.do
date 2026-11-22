* rubin_contrast (code/lib/rubin.do) reproduces two examples worked by hand. Run by run_all.do.
* Five implicates, two coefficients: (1,0), (2,0), (3,0), (4,0), (5,0), each with the identity as covariance.
set varabbrev off
matrix B = (1, 0 \ 2, 0 \ 3, 0 \ 4, 0 \ 5, 0)
matrix V = I(2) \ I(2) \ I(2) \ I(2) \ I(2)

* One combination, the first coefficient: mean 3, within 1, between 2.5, total 1 + 1.2*2.5 = 4, se 2;
* r = 3, df = 4*(1 + 1/3)^2 = 64/9. F = t^2 = 2.25 with the same df.
matrix R = (1, 0)
rubin_contrast B V R
assert reldif(r(b), 3) < 1e-12 & reldif(r(se), 2) < 1e-12 & reldif(r(df), 64/9) < 1e-12
assert reldif(r(F), 2.25) < 1e-12 & reldif(r(df2), 64/9) < 1e-12 & r(df1) == 1
assert reldif(r(p), 2*ttail(64/9, 1.5)) < 1e-12 & reldif(r(pF), r(p)) < 1e-10
assert reldif(r(lo), 3 - 2*invttail(64/9, 0.025)) < 1e-12
assert reldif(r(chi2_imp1), 1) < 1e-12

* Both coefficients zero: Qbar = (3, 0), Ubar = I, between = diag(2.5, 0), r1 = 1.2*2.5/2 = 1.5,
* D1 = 9/(2*2.5) = 1.8; t = 2*4 = 8 > 4, so df2 = 4 + 4*(1 + 0.75/1.5)^2 = 13.
matrix R = I(2)
rubin_contrast B V R
assert reldif(r(F), 1.8) < 1e-12 & r(df1) == 2 & reldif(r(df2), 13) < 1e-12
assert reldif(r(pF), Ftail(2, 13, 1.8)) < 1e-12
assert r(b) >= .
display as result "RUBIN TEST: PASS"
