<!-- Written by code/02_analysis/11_tests.py from output/tables/tests_rubin.csv (Stata). Do not edit by hand. -->

Lambda rule: `thesis`. Five implicates, SCF weights, robust standard errors within each implicate, Rubin's rules. Intervals are 95%, from the t distribution with Rubin's degrees of freedom.

**Gains and losses (thesis Table 6).** Participation probit; the experienced return is split into the part from years with a positive real return and the part from years with a negative one.

| Sample | Lambda | Symmetric | Gains | Losses | Gains minus losses | 95% interval | p (equal) | Joint F, both zero | Thesis method: chi2 on implicate 1 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Pooled | 1.0 | 7.601 (1.904) | 7.735 (3.158) | 7.335 (4.622) | 0.400 (6.753) | -12.86 to 13.66 | 0.953 | 7.95 (p = 0.0004) | 0.001 (p = 0.979) |
| Before 2008 | 1.0 | 8.947 (2.639) | 9.024 (3.849) | 8.714 (8.424) | 0.310 (10.804) | -20.87 to 21.49 | 0.977 | 5.80 (p = 0.0031) | 0.008 (p = 0.929) |
| After 2008 | 1.0 | -5.722 (12.146) | -33.674 (17.750) | 8.632 (12.894) | -42.306 (17.578) | -77.10 to -7.51 | 0.018 | 2.94 (p = 0.0591) | 4.139 (p = 0.042) |

**Step function (thesis Table 9).** Coefficients on the plain average return in each of S equal pieces of the household head's history, earliest piece first. "All equal" is the D1 test of Li, Raghunathan and Rubin (1991), compared with an F distribution.

| Sample | Pieces | Coefficients, earliest to most recent | Most recent minus earliest | 95% interval | All equal: F (df) | p | Thesis method: chi2 on implicate 1 (p) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Pooled | 2 | 1.378** (0.652); 3.240*** (1.105) | 1.863 (0.651) | 0.59 to 3.14 | 8.19 (1, 3530) | 0.0042 | 7.38 (0.0066) |
| Pooled | 3 | 0.728* (0.409); 1.946*** (0.660); 2.729** (1.058) | 2.000 (0.844) | 0.33 to 3.67 | 4.50 (2, 269) | 0.0119 | 8.07 (0.0177) |
| Pooled | 4 | 0.631** (0.317); 1.313*** (0.408); 2.312*** (0.610); 2.781*** (0.843) | 2.150 (0.721) | 0.74 to 3.56 | 4.90 (3, 4494) | 0.0021 | 14.19 (0.0027) |
| Before 2008 | 2 | 1.651** (0.810); 4.672*** (1.657) | 3.020 (1.160) | 0.75 to 5.29 | 6.78 (1, 2101) | 0.0093 | 5.59 (0.0180) |
| Before 2008 | 3 | 0.430 (0.517); 1.802** (0.850); 1.919 (1.767) | 1.489 (1.544) | -1.55 to 4.53 | 3.53 (2, 410) | 0.0301 | 6.30 (0.0428) |
| Before 2008 | 4 | 0.569 (0.430); 1.356*** (0.509); 2.710*** (0.871); 3.196** (1.292) | 2.626 (1.097) | 0.47 to 4.78 | 3.41 (3, 2845) | 0.0168 | 9.05 (0.0286) |
| After 2008 | 2 | 1.750 (1.455); 4.715** (2.323) | 2.965 (1.482) | 0.05 to 5.88 | 4.00 (1, 453) | 0.0461 | 2.95 (0.0858) |
| After 2008 | 3 | 0.337 (0.971); -0.393 (1.797); 0.306 (2.393) | -0.031 (1.968) | -3.90 to 3.84 | 1.09 (2, 148) | 0.3405 | 1.44 (0.4877) |
| After 2008 | 4 | 0.457 (0.797); -0.962 (1.338); 0.266 (1.718); 0.551 (1.885) | 0.094 (1.592) | -3.03 to 3.22 | 2.68 (3, 528) | 0.0463 | 5.93 (0.1150) |

Stars on single coefficients: *** p < 0.01, ** p < 0.05, * p < 0.10.
