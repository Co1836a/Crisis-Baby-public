<!-- Written by code/02_analysis/13_lambda_rule.py from output/tables/lambda_rule.csv (Stata) and lambda_profile.csv. Do not edit by hand. -->

Rule: for each outcome and sample, the lambda on the grid -1 to 5 (step 0.1) with the highest log-likelihood summed over the five implicates. Probit coefficients on the experienced return, five implicates, Rubin's rules, robust standard errors. "Within 1.92": grid points whose log-likelihood, as the mean over the five implicates with weights averaging one, is within 1.92 of the best; a rough 95% set, not a test. "Other peaks": every other local maximum on the grid, with its gap to the best in the same units (a peak at the first or last grid point means the log-likelihood is still rising there).

| Outcome | Sample | Thesis lambda | Coefficient there | Chosen lambda | Coefficient there | Within 1.92 | Other peaks (gap) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Participation | Pooled | 1.0 | 7.819 (1.800) | 1.1 | 7.735 (1.758) | 0.9 to 1.4 | -1.0 (-12.79); 5.0 (-15.47) |
| Participation | Before 2008 | 1.2 | 10.016 (2.593) | 1.2 | 10.016 (2.593) | 0.9 to 1.5 | -1.0 (-13.47); 5.0 (-14.23) |
| Participation | After 2008 | 0.0 | -0.131 (2.595) | 2.2 | 8.610 (4.584) | -1.0 to -0.5; 0.4 to 0.9; 1.4 to 4.9 | -1.0 (-1.64); 0.7 (-1.31) |
| Taxable | Pooled | 1.0 | 2.320 (1.875) | 0.6 | 2.538 (1.811) | -1.0 to 5.0 | 5.0 (-1.39) |
| Taxable | Before 2008 | 1.0 | 5.709 (2.538) | 0.7 | 5.481 (2.338) | 0.2 to 1.3 | 5.0 (-4.34) |
| Taxable | After 2008 | 1.0 | -3.301 (10.762) | 2.0 | 10.962 (5.914) | -1.0 to -0.9; 0.2 to 0.8; 1.3 to 4.7 | -1.0 (-1.82); 0.5 (-1.33) |
| Retirement | Pooled | 1.0 | 5.840 (1.853) | 1.5 | 6.165 (1.628) | 1.2 to 2.1 | -0.4 (-9.04) |
| Retirement | Before 2008 | 1.0 | 6.061 (2.683) | 1.5 | 7.298 (2.656) | 1.1 to 2.0 | -0.7 (-5.32); 5.0 (-7.23) |
| Retirement | After 2008 | 1.0 | -12.096 (10.652) | 0.7 | -11.455 (7.573) | -1.0 to 5.0 | -1.0 (-0.72); 2.2 (-1.12); 5.0 (-1.53) |
