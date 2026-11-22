<!-- Written by code/02_analysis/16_probit_scale.py from output/tables/probit_scale.csv (Stata). Do not edit by hand. -->

Participation, main specification (`eligibility`). Five implicates, Rubin's rules, robust standard errors; marginal effects and ratios by the delta method within each implicate. "Common lambda": both periods at the lambda chosen on the pooled sample, so that the experienced return is in the same units; "own lambda": each period at the lambda it chooses. The difference is after 2008 less before 2008; the two samples are independent.

| Measure of the experience effect | Lambda | Before 2008 | After 2008 | Difference | t |
| --- | --- | --- | --- | --- | --- |
| Probit coefficient | 1.1 (common) | 9.784 (2.583) | -1.734 (11.076) | -11.518 (11.452) | -1.01 |
| Average marginal effect | 1.1 (common) | 2.734 (0.720) | -0.432 (2.756) | -3.167 (2.871) | -1.10 |
| Ratio to the college coefficient | 1.1 (common) | 14.610 (4.046) | -2.494 (15.702) | -17.103 (16.265) | -1.05 |
| Linear probability model | 1.1 (common) | 2.641 (0.733) | -0.950 (2.932) | -3.591 (3.039) | -1.18 |
| Probit coefficient | 1.2 and 2.2 (own) | 10.016 (2.593) | 8.610 (4.584) | -1.406 (5.249) | -0.27 |
| Average marginal effect | 1.2 and 2.2 (own) | 2.799 (0.723) | 2.141 (1.139) | -0.658 (1.343) | -0.49 |
| Ratio to the college coefficient | 1.2 and 2.2 (own) | 14.960 (4.070) | 12.184 (6.562) | -2.776 (7.580) | -0.37 |
| Linear probability model | 1.2 and 2.2 (own) | 2.713 (0.738) | 2.151 (1.246) | -0.563 (1.438) | -0.39 |

**Coefficients on the controls, common lambda.** Under a pure change of scale every ratio in the last column would be the same number.

| Control | Before 2008 | After 2008 | After / before |
| --- | --- | --- | --- |
| `educ_hs` | 0.313 (0.053) | 0.253 (0.049) | 0.81 |
| `educ_somecol` | 0.496 (0.052) | 0.417 (0.049) | 0.84 |
| `educ_college` | 0.671 (0.055) | 0.706 (0.051) | 1.05 |
| `married_d` | -0.000 (0.030) | -0.041 (0.030) | 84.87 |
| `race_white` | 0.376 (0.031) | 0.387 (0.028) | 1.03 |
| `retired` | 0.144 (0.045) | 0.057 (0.043) | 0.40 |
| `self_employed` | -0.077 (0.040) | -0.028 (0.045) | 0.36 |
| `has_db_pension` | -0.191 (0.028) | -0.276 (0.031) | 1.44 |
| `plan_eligible` | 0.882 (0.031) | 1.086 (0.034) | 1.23 |

**Pooled model, lambda 1.1:** experienced return, its interaction with the post-2008 period, and an error standard deviation of exp(omega) after 2008 (1 before).

| Model | Experienced return | x post-2008 | omega (log of the post-2008 error s.d.) | Log-likelihood, mean of five |
| --- | --- | --- | --- | --- |
| Probit | 9.356 (2.447) | -8.790 (7.564) | 0 (fixed) | -21142.54 |
| Heteroskedastic probit | 8.997 (2.383) | -9.486 (7.093) | -0.142 (0.028) | -21122.31 |
