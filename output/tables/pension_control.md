<!-- Written by code/02_analysis/14_pension_control.py from output/tables/pension_control.csv (Stata). Do not edit by hand. -->

Participation probit under each pension control; the main specification is `eligibility`. Defined-benefit coverage is a control in every row. Coefficient on the experienced return (standard error): five implicates, Rubin's rules, robust standard errors. "Main lambda": the lambda that the main specification chooses in that sample, so that only the control differs between rows. "Own lambda": the lambda that the row's own specification chooses. Log-likelihood: mean of five implicates, weights averaging one, at the own lambda.

| Pension control | Sample | Main lambda | Coefficient there | Own lambda | Coefficient there | Coefficient on the control (own lambda) | Log-likelihood |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Holds an account plan (thesis) | Pooled | 1.1 | 7.353 (1.875) | 0.9 | 7.687 (1.927) | 1.699 (0.030) | -17997.1 |
| Holds an account plan (thesis) | Before 2008 | 1.2 | 9.239 (2.688) | 1.1 | 9.172 (2.671) | 1.569 (0.036) | -11094.4 |
| Holds an account plan (thesis) | After 2008 | 2.2 | 9.064 (5.058) | 2.5 | 7.867 (4.305) | 1.919 (0.051) | -6816.7 |
| In a plan or eligible (main) | Pooled | 1.1 | 7.735 (1.758) | 1.1 | 7.735 (1.758) | 0.964 (0.023) | -21143.8 |
| In a plan or eligible (main) | Before 2008 | 1.2 | 10.016 (2.593) | 1.2 | 10.016 (2.593) | 0.882 (0.031) | -12807.3 |
| In a plan or eligible (main) | After 2008 | 2.2 | 8.610 (4.584) | 2.2 | 8.610 (4.584) | 1.087 (0.034) | -8261.4 |
| Employer offers a plan | Pooled | 1.1 | 7.324 (1.746) | 1.1 | 7.324 (1.746) | 0.882 (0.023) | -21457.4 |
| Employer offers a plan | Before 2008 | 1.2 | 9.757 (2.584) | 1.3 | 9.840 (2.578) | 0.812 (0.032) | -12959.7 |
| Employer offers a plan | After 2008 | 2.2 | 7.811 (4.564) | 2.2 | 7.811 (4.564) | 0.982 (0.032) | -8428.2 |
| No account-plan control | Pooled | 1.1 | 6.683 (1.704) | 1.2 | 6.607 (1.653) |  | -22649.6 |
| No account-plan control | Before 2008 | 1.2 | 10.264 (2.530) | 1.3 | 10.461 (2.522) |  | -13534.4 |
| No account-plan control | After 2008 | 2.2 | 7.147 (4.323) | 2.1 | 7.646 (4.617) |  | -9054.8 |

**Share of households with each pension variable, by wave** (sample of the regressions, SCF weights, five implicates).

| Wave | Defined-benefit coverage | Holds an account plan | In a plan or eligible | Employer offers a plan |
| --- | --- | --- | --- | --- |
| 1989 | 49.9% | 24.7% | 52.3% | 56.8% |
| 1992 | 46.0% | 26.4% | 53.4% | 57.8% |
| 1995 | 41.0% | 33.1% | 53.9% | 58.5% |
| 1998 | 36.0% | 38.3% | 55.9% | 59.8% |
| 2001 | 34.5% | 39.2% | 57.1% | 60.6% |
| 2004 | 34.2% | 38.1% | 55.9% | 60.4% |
| 2007 | 32.9% | 40.6% | 56.0% | 59.2% |
| 2010 | 31.4% | 38.1% | 52.0% | 55.6% |
| 2013 | 32.0% | 37.2% | 50.8% | 53.9% |
| 2016 | 29.6% | 36.8% | 50.8% | 53.7% |
| 2019 | 29.2% | 37.3% | 51.0% | 53.8% |
