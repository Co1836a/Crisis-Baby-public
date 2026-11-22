<!-- Written by code/02_analysis/11_tests.py from output/tables/tests_rubin.csv (Stata). Do not edit by hand. -->

Lambda rule: `sum5`. Five implicates, SCF weights, robust standard errors within each implicate, Rubin's rules. Intervals are 95%, from the t distribution with Rubin's degrees of freedom.

**Gains and losses (thesis Table 6).** Participation probit; the experienced return is split into the part from years with a positive real return and the part from years with a negative one.

| Sample | Lambda | Symmetric | Gains | Losses | Gains minus losses | 95% interval | p (equal) | Joint F, both zero | Thesis method: chi2 on implicate 1 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Pooled | 1.1 | 7.735 (1.758) | 9.826 (3.123) | 3.980 (4.410) | 5.845 (6.642) | -7.20 to 18.89 | 0.379 | 9.72 (p = 0.0001) | 1.018 (p = 0.313) |
| Before 2008 | 1.2 | 10.016 (2.593) | 10.396 (3.868) | 9.011 (7.596) | 1.384 (10.014) | -18.25 to 21.02 | 0.890 | 7.71 (p = 0.0005) | 0.035 (p = 0.852) |
| After 2008 | 2.2 | 8.610 (4.584) | 34.484 (17.865) | 5.583 (4.870) | 28.901 (18.937) | -8.23 to 66.03 | 0.127 | 2.70 (p = 0.0677) | 2.233 (p = 0.135) |

**Step function (thesis Table 9).** Coefficients on the plain average return in each of S equal pieces of the household head's history, earliest piece first. "All equal" is the D1 test of Li, Raghunathan and Rubin (1991), compared with an F distribution.

| Sample | Pieces | Coefficients, earliest to most recent | Most recent minus earliest | 95% interval | All equal: F (df) | p | Thesis method: chi2 on implicate 1 (p) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Pooled | 2 | 0.995* (0.592); 3.050*** (1.042) | 2.054 (0.614) | 0.85 to 3.26 | 11.20 (1, 7695) | 0.0008 | 10.35 (0.0013) |
| Pooled | 3 | 0.454 (0.371); 1.829*** (0.623); 2.600*** (0.979) | 2.146 (0.768) | 0.64 to 3.66 | 6.79 (2, 424) | 0.0012 | 14.14 (0.0009) |
| Pooled | 4 | 0.417 (0.288); 1.149*** (0.391); 2.213*** (0.584); 2.450*** (0.799) | 2.033 (0.680) | 0.70 to 3.37 | 6.49 (3, 3491) | 0.0002 | 20.20 (0.0002) |
| Before 2008 | 2 | 1.717** (0.761); 5.691*** (1.578) | 3.974 (1.093) | 1.83 to 6.12 | 13.21 (1, 11965) | 0.0003 | 12.29 (0.0005) |
| Before 2008 | 3 | 0.384 (0.476); 2.026** (0.803); 2.730 (1.673) | 2.346 (1.459) | -0.52 to 5.21 | 4.90 (2, 340) | 0.0080 | 10.40 (0.0055) |
| Before 2008 | 4 | 0.553 (0.397); 1.310*** (0.489); 3.099*** (0.839); 3.468*** (1.223) | 2.915 (1.036) | 0.88 to 4.95 | 5.12 (3, 1603) | 0.0016 | 16.12 (0.0011) |
| After 2008 | 2 | 0.776 (1.312); 4.034* (2.104) | 3.258 (1.354) | 0.60 to 5.92 | 5.79 (1, 701) | 0.0163 | 4.43 (0.0353) |
| After 2008 | 3 | -0.267 (0.885); -0.661 (1.630); 0.162 (2.141) | 0.429 (1.734) | -2.98 to 3.83 | 1.18 (2, 338) | 0.3097 | 1.74 (0.4191) |
| After 2008 | 4 | 0.148 (0.721); -1.113 (1.169); 0.177 (1.533); 0.114 (1.686) | -0.034 (1.441) | -2.86 to 2.79 | 2.90 (3, 1273) | 0.0341 | 6.27 (0.0991) |

Stars on single coefficients: *** p < 0.01, ** p < 0.05, * p < 0.10.
