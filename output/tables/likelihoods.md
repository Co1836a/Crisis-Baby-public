<!-- Written by code/02_analysis/12_likelihoods.py from output/tables/likelihoods.csv (Stata). Do not edit by hand. -->

Lambda rule: `sum5` (each form at the parameter that is best on the five implicates together). Weights average one on the pooled sample, so log-likelihoods are on the scale of one dataset and gaps are in log points. "Mean of five" is the mean over the five implicates. A star marks a parameter at the edge of its grid.

**Weighting forms (thesis Table 10).** Participation probit; gap = log-likelihood minus that of the best form in the same sample.

| Sample | Form | Parameter | Coefficient (s.e.) | Log-likelihood, mean of five | Gap, mean of five | Gap, implicate 1 |
| --- | --- | --- | --- | --- | --- | --- |
| Pooled | Power (lambda) | 1.1 | 7.735 (1.758) | -21,143.76 | 0.00 | 0.00 |
| Pooled | Exponential (rho) | 0.145 | 58.735 (24.897) | -21,154.86 | -11.11 | -9.56 |
| Pooled | Hyperbolic (h) | 0.20 | 2.791 (2.587) | -21,158.28 | -14.52 | -12.64 |
| Before 2008 | Power (lambda) | 1.2 | 10.016 (2.593) | -12,807.26 | 0.00 | 0.00 |
| Before 2008 | Exponential (rho) | 0.110 | 29.525 (14.704) | -12,817.71 | -10.45 | -8.96 |
| Before 2008 | Hyperbolic (h) | 0.20 | 5.363 (3.207) | -12,819.20 | -11.94 | -10.41 |
| After 2008 | Power (lambda) | 2.2 | 8.610 (4.584) | -8,261.44 | 0.00 | 0.00 |
| After 2008 | Exponential (rho) | 0.080 | -24.269 (19.891) | -8,262.79 | -1.35 | -1.60 |
| After 2008 | Hyperbolic (h) | 2.00* | -4.404 (9.728) | -8,263.72 | -2.28 | -1.92 |

**Split statistic.** 2 x (log-likelihood before 2008 + after 2008 - pooled), power form, each sample at its own lambda: 150.11 as the mean of five implicates, 142.08 on implicate 1, for 64 more parameters in the split model. Descriptive only: with survey weights and a searched lambda it has no chi-squared distribution, and Phase 2 replaces it with a test against simulated noise.
