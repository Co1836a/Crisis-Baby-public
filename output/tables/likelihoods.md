<!-- Written by code/02_analysis/12_likelihoods.py from output/tables/likelihoods.csv (Stata). Do not edit by hand. -->

Lambda rule: `sum5` (each form at the parameter that is best on the five implicates together). Weights average one on the pooled sample, so log-likelihoods are on the scale of one dataset and gaps are in log points. "Mean of five" is the mean over the five implicates. A star marks a parameter at the edge of its grid.

**Weighting forms (thesis Table 10).** Participation probit; gap = log-likelihood minus that of the best form in the same sample.

| Sample | Form | Parameter | Coefficient (s.e.) | Log-likelihood, mean of five | Gap, mean of five | Gap, implicate 1 |
| --- | --- | --- | --- | --- | --- | --- |
| Pooled | Power (lambda) | 0.9 | 7.687 (1.927) | -17,997.13 | 0.00 | 0.00 |
| Pooled | Exponential (rho) | 0.125 | 47.208 (17.370) | -18,003.61 | -6.48 | -4.96 |
| Pooled | Hyperbolic (h) | 0.20 | 5.170 (2.892) | -18,006.41 | -9.28 | -6.99 |
| Before 2008 | Power (lambda) | 1.1 | 9.172 (2.671) | -11,094.41 | 0.00 | 0.00 |
| Before 2008 | Exponential (rho) | 0.110 | 35.545 (15.688) | -11,100.35 | -5.94 | -4.04 |
| Before 2008 | Hyperbolic (h) | 0.15 | 5.816 (3.182) | -11,102.32 | -7.91 | -5.63 |
| After 2008 | Power (lambda) | 2.5 | 7.867 (4.305) | -6,816.74 | 0.00 | 0.00 |
| After 2008 | Exponential (rho) | 0.000* | 2.140 (2.867) | -6,818.69 | -1.95 | -0.77 |
| After 2008 | Hyperbolic (h) | 0.00* | 2.140 (2.867) | -6,818.69 | -1.95 | -0.77 |

**Split statistic.** 2 x (log-likelihood before 2008 + after 2008 - pooled), power form, each sample at its own lambda: 171.97 as the mean of five implicates, 163.95 on implicate 1, for 64 more parameters in the split model. Descriptive only: with survey weights and a searched lambda it has no chi-squared distribution, and Phase 2 replaces it with a test against simulated noise.
