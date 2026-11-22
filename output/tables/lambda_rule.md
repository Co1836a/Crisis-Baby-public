<!-- Written by code/02_analysis/13_lambda_rule.py from output/tables/lambda_rule.csv (Stata) and lambda_profile.csv. Do not edit by hand. -->

Rule: for each outcome and sample, the lambda on the grid -1 to 5 (step 0.1) with the highest log-likelihood summed over the five implicates. Probit coefficients on the experienced return, five implicates, Rubin's rules, robust standard errors. "Within 1.92": grid points whose log-likelihood, as the mean over the five implicates with weights averaging one, is within 1.92 of the best; a rough 95% set, not a test. "Other peaks": every other local maximum on the grid, with its gap to the best in the same units (a peak at the first or last grid point means the log-likelihood is still rising there).

| Outcome | Sample | Thesis lambda | Coefficient there | Chosen lambda | Coefficient there | Within 1.92 | Other peaks (gap) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Participation | Pooled | 1.0 | 7.601 (1.904) | 0.9 | 7.687 (1.927) | 0.7 to 1.2 | -1.0 (-11.43); 5.0 (-12.54) |
| Participation | Before 2008 | 1.2 | 9.239 (2.688) | 1.1 | 9.172 (2.671) | 0.8 to 1.5 | -1.0 (-10.47); 5.0 (-10.50) |
| Participation | After 2008 | 0.0 | 2.140 (2.867) | 2.5 | 7.867 (4.305) | -1.0 to -0.1; 0.6 to 0.9; 1.4 to 5.0 | -0.6 (-0.91); 0.8 (-1.77) |
| Taxable | Pooled | 1.0 | 2.024 (1.876) | 0.5 | 2.313 (1.718) | -1.0 to 5.0 | 5.0 (-1.32) |
| Taxable | Before 2008 | 1.0 | 5.307 (2.540) | 0.7 | 5.207 (2.342) | 0.1 to 1.3 | 5.0 (-3.89) |
| Taxable | After 2008 | 1.0 | -3.210 (10.767) | 2.0 | 10.956 (5.925) | -1.0 to -0.8; 0.2 to 0.8; 1.3 to 4.8 | -1.0 (-1.78); 0.6 (-1.39) |
| Retirement | Pooled | 1.0 | 5.445 (2.007) | 1.2 | 5.394 (1.945) | 0.8 to 2.0 | -0.9 (-5.70); 5.0 (-6.21) |
| Retirement | Before 2008 | 1.0 | 6.256 (2.875) | 1.3 | 6.875 (2.921) | 0.8 to 1.9 | -0.7 (-4.11); 5.0 (-4.91) |
| Retirement | After 2008 | 1.0 | -13.631 (12.061) | -0.9 | 0.782 (0.499) | -1.0 to 5.0 | 0.9 (-0.30); 2.5 (-1.13) |
