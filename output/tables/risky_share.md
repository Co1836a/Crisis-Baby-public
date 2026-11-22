<!-- Written by code/02_analysis/15_risky_share.py from output/tables/risky_share.csv (Stata) and lambda_profile.csv. Do not edit by hand. -->

Pooled sample, 1989-2019. Coefficient on the experienced return (standard error) and 95% interval: five implicates, Rubin's rules, robust standard errors. "Chosen" is the lambda with the highest log-likelihood summed over the five implicates in the row's own model under the main controls; "thesis" is the thesis lambda. "Within 1.92": the number of the grid's lambdas whose log-likelihood, as the mean over the five implicates, is within 1.92 of the best. The average marginal effect of the fractional probit is in the units of the share, as the least-squares coefficient is.

| Outcome | Controls | Lambda | Coefficient | 95% interval | Average marginal effect | N (implicate 1) |
| --- | --- | --- | --- | --- | --- | --- |
| Risky share, participants (least squares) | main (`eligibility`) | -0.6 (chosen) | -0.216 (0.101) | -0.42 to -0.02 |  | 28216 |
| Risky share, participants (least squares) | main (`eligibility`) | 0.0 (thesis) | -0.416 (0.254) | -0.92 to 0.08 |  | 28216 |
| Risky share, participants (least squares) | thesis controls | -0.6 (chosen) | -0.133 (0.090) | -0.31 to 0.05 |  | 28216 |
| Risky share, participants (least squares) | thesis controls | 0.0 (thesis) | -0.126 (0.232) | -0.58 to 0.33 |  | 28216 |
| Risky share, all households (fractional probit) | main (`eligibility`) | 1.1 (chosen) | 3.903 (1.227) | 1.50 to 6.31 | 1.070 (0.336) | 44473 |
| Risky share, all households (fractional probit) | main (`eligibility`) | 0.0 (thesis) | -0.738 (0.649) | -2.01 to 0.54 | -0.202 (0.178) | 44473 |
| Risk tolerance (ordered probit) | main (`eligibility`) | 1.7 (chosen) | 2.560 (1.132) | 0.34 to 4.78 |  | 44473 |
| Risk tolerance (ordered probit) | main (`eligibility`) | 1.5 (thesis) | 2.655 (1.192) | 0.32 to 4.99 |  | 44473 |
| Risk tolerance (ordered probit) | thesis controls | 1.7 (chosen) | 1.521 (1.132) | -0.70 to 3.74 |  | 44473 |
| Risk tolerance (ordered probit) | thesis controls | 1.5 (thesis) | 1.581 (1.192) | -0.75 to 3.92 |  | 44473 |

| Search | Chosen lambda | Within 1.92 | Log-likelihood at the thesis lambda, less the best |
| --- | --- | --- | --- |
| Risky share, participants (least squares) | -0.6 | 10 of 61 | -2.24 |
| Risky share, all households (fractional probit) | 1.1 | 21 of 61 | -3.30 |
| Risk tolerance (ordered probit) | 1.7 | 22 of 61 | -0.10 |
