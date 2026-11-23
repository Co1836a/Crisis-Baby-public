<!-- Written by code/02_analysis/19_age_profiles.py from output/tables/age_profiles.csv (Stata). Do not edit by hand. -->

Participation probit, main specification (`eligibility`), pooled sample: one slope on the experienced return before 2008 and one after, with the age profile named in each row. Five implicates; standard errors in parentheses from the Fed's replicate weights (Step 1.4 recipe); p: test that the two slopes are equal. Robust s.e.: Rubin's rules with the sandwich variance, for the difference. Log-likelihood: mean of the five implicates, weights averaging one. Slopes at different lambdas are in different units: compare the periods in the first block.

| Lambda before, after | Age profile | Before 2008 | After 2008 | After minus before | p | Robust s.e. | Log-likelihood | Parameters |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| **One common lambda (the pooled choice)** | | | | | | | | |
| 1.1, 1.1 | Common | 9.356 (2.192) | 0.565 (4.815) | -8.790 (6.104) | 0.152 | 7.564 | -21142.54 | 98 |
| 1.1, 1.1 | Common plus a linear tilt after 2008 | 10.112 (2.222) | 4.169 (4.926) | -5.943 (6.133) | 0.334 | 7.566 | -21140.07 | 99 |
| 1.1, 1.1 | Period-specific | 9.971 (2.317) | -1.516 (7.922) | -11.487 (8.442) | 0.176 | 11.226 | -21110.53 | 148 |
| 1.1, 1.1 | Period-specific, and every control coefficient too (two subsamples) | 9.784 (2.288) | -1.734 (8.089) | -11.518 (8.585) | 0.182 | 11.452 | -21071.40 | 161 |
| **Each period at the lambda its subsample chooses** | | | | | | | | |
| 1.2, 2.2 | Common | 9.011 (2.087) | 1.340 (2.565) | -7.671 (3.838) | 0.047 | 4.868 | -21142.87 | 98 |
| 1.2, 2.2 | Common plus a linear tilt after 2008 | 10.074 (2.114) | 7.848 (3.049) | -2.226 (4.057) | 0.583 | 5.051 | -21137.68 | 99 |
| 1.2, 2.2 | Period-specific | 10.194 (2.286) | 8.459 (3.293) | -1.735 (4.103) | 0.673 | 5.150 | -21107.89 | 148 |
| 1.2, 2.2 | Period-specific, and every control coefficient too (two subsamples) | 10.016 (2.256) | 8.610 (3.402) | -1.406 (4.178) | 0.737 | 5.249 | -21068.70 | 161 |
| **The pair each model chooses itself** | | | | | | | | |
| 1.0, 2.5 | Common | 9.077 (2.089) | 2.008 (2.216) | -7.069 (3.425) | 0.040 | 4.308 | -21142.16 | 98 |
| 1.2, 2.2 | Common plus a linear tilt after 2008 | as in the block above | | | | | | |
| 1.2, 2.2 | Period-specific | as in the block above | | | | | | |
| 1.2, 2.2 | Period-specific, and every control coefficient too (two subsamples) | as in the block above | | | | | | |

**Did the age profile move after 2008?** The tilt: change after 2008 in the slope of the age profile, in probit index units per ten years of age (negative: after 2008 the old participate less, relative to the young, than before). The joint test: all post-2008 age dummies of the period-specific model are zero (D1 statistic over the five implicates). Both with robust variances.

| Lambda before, after | Tilt per ten years of age | t | Joint test of the post-2008 age dummies |
| --- | --- | --- | --- |
| 1.1, 1.1 (common) | -0.0257 (0.0150) | -1.71 | F(50, 28509) = 0.80, p = 0.84; lambdas 1.1, 1.1 |
| 1.2, 2.2 (periods) | -0.0445 (0.0176) | -2.53 | F(50, 28999) = 0.87, p = 0.72; lambdas 1.2, 2.2 |
| 1.2, 2.2 (own) | -0.0445 (0.0176) | -2.53 | F(50, 28999) = 0.87, p = 0.72; lambdas 1.2, 2.2 |

**The lambda pair each two-period model chooses** (alternating grid searches; log-likelihood summed over the five implicates). "Within 1.92": grid values of one period's lambda, the other's held at its choice, whose log-likelihood (mean of five implicates) is within 1.92 of the best; a rough 95% set, not a test.

| Age profile | Lambda before 2008 | Within 1.92 | Lambda after 2008 | Within 1.92 |
| --- | --- | --- | --- | --- |
| Common | 1.0 | 0.7 to 1.3 | 2.5 | -1.0 to 5.0 |
| Common plus a linear tilt after 2008 | 1.2 | 0.9 to 1.5 | 2.2 | 1.2 to 4.5 |
| Period-specific | 1.2 | 0.9 to 1.5 | 2.2 | -1.0 to -0.6; 0.4 to 0.9; 1.4 to 4.9 |

**Read with the bootstrap of Step 1.4.** Every standard error above holds lambda fixed. After 2008 the data do not pin lambda down: with the search redone in each of 1000 draws (two subsamples), the 95% interval of the post-2008 slope is -24.58 to 19.77, and that of after minus before is -30.52 to 10.62 at one common lambda and -35.72 to 10.32 with each period's own (`output/tables/bootstrap.md`).
