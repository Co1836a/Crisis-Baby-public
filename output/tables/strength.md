<!-- Written by code/02_analysis/20_strength.py from output/tables/strength.csv (Stata). Do not edit by hand. -->

Participation, main specification (`eligibility`). Five implicates; standard errors in parentheses and p-values from the Fed's replicate weights (Step 1.4 recipe).

**Strength at a fixed lambda.** The two-period model of Step 2.1 with the same lambda in both periods, so that the two slopes are in the same units. p: test that they are equal. First row: the lambda the pooled sample chooses.

| Lambda | Age profile | Before 2008 | After 2008 | After minus before | t | p | 95% interval of the difference |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1.1 (pooled choice) | Common | 9.356 (2.192) | 0.565 (4.815) | -8.790 (6.104) | -1.44 | 0.152 | -20.86 to 3.28 |
| 1.1 (pooled choice) | Period-specific | 9.971 (2.317) | -1.516 (7.922) | -11.487 (8.442) | -1.36 | 0.176 | -28.22 to 5.25 |
| 0.0 | Common | 1.588 (0.931) | -2.970 (1.569) | -4.558 (1.701) | -2.68 | 0.008 | -7.93 to -1.19 |
| 0.0 | Period-specific | 1.327 (1.032) | -0.245 (1.772) | -1.572 (1.841) | -0.85 | 0.394 | -5.20 to 2.05 |
| 1.0 | Common | 9.384 (2.179) | 0.194 (4.868) | -9.190 (6.087) | -1.51 | 0.134 | -21.25 to 2.87 |
| 1.0 | Period-specific | 9.573 (2.323) | -6.227 (7.986) | -15.800 (8.425) | -1.88 | 0.064 | -32.55 to 0.95 |
| 2.5 | Common | 2.648 (1.470) | 3.680 (2.237) | 1.032 (3.036) | 0.34 | 0.734 | -4.93 to 6.99 |
| 2.5 | Period-specific | 4.120 (1.526) | 7.089 (2.802) | 2.970 (3.349) | 0.89 | 0.376 | -3.62 to 9.56 |

**Standardised effect.** The two subsamples of Phase 1. Average marginal effect of the experienced return times the gap between its 90th and 10th percentiles in the period's sample, in percentage points of participation: the difference in participation between a household at the 90th and one at the 10th percentile of experience. "Within waves": the same with the experienced return measured from its mean in the survey wave, which is the variation the slope is estimated from (year effects absorb the rest). The spread is treated as a known scale.

| Lambda | Period | Average marginal effect | Spread, p90 - p10 | Standardised effect, points | Spread within waves | Standardised effect within waves, points |
| --- | --- | --- | --- | --- | --- | --- |
| 1.2 (its own) | Before 2008 | 2.799 (0.622) | 0.0332 | 9.3 (2.1) | 0.0146 | 4.1 (0.9) |
| 2.2 (its own) | After 2008 | 2.141 (0.843) | 0.0212 | 4.5 (1.8) | 0.0102 | 2.2 (0.9) |
| | After minus before | | | -4.8 (2.8), p = 0.090 | | -1.9 (1.3), p = 0.136 |
| 1.1 (pooled choice) | Before 2008 | 2.734 (0.631) | 0.0317 | 8.7 (2.0) | 0.0141 | 3.8 (0.9) |
| 1.1 (pooled choice) | After 2008 | -0.432 (2.009) | 0.0123 | -0.5 (2.5) | 0.0064 | -0.3 (1.3) |
| | After minus before | | | -9.2 (3.3), p = 0.006 | | -4.1 (1.6), p = 0.013 |

**With the lambda searched in every bootstrap draw** (1000 draws of Step 1.4; each period at the lambda the draw chooses; standardised effect = coefficient x full-sample ratio of marginal effect to coefficient x full-sample spread, both at that lambda). 95% percentile intervals, in points. The standard errors in the table above hold lambda fixed and so understate the uncertainty after 2008.

| | Before 2008 | After 2008 | After minus before | Share of draws with a smaller effect after 2008 |
| --- | --- | --- | --- | --- |
| Standardised effect | 5.0 to 14.5 | -7.4 to 9.3 | -19.0 to 1.8 | 0.943 |
| Standardised effect within waves | 2.3 to 6.2 | -4.8 to 4.6 | -9.6 to 1.0 | 0.905 |

For comparison, the coefficients themselves in the same draws (`output/tables/bootstrap.md`): after minus before -30.52 to 10.62 at one common lambda (0.857 of draws below zero) and -35.72 to 10.32 with each period's own lambda (0.674), where the two coefficients are in different units.
