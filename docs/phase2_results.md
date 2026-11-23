# Phase 2 results (plan Section 4)

One section per plan step, as in `docs/phase1_results.md`. Numbers are written by code into `output/tables/`;
this file only comments on them. Every table is computed twice, in Stata (the numbers that are reported) and
in Python (the check), and the two are compared row by row.

**Steps 2.1 and 2.2 were run on 22-23 November 2026, before Gate 1** (Steps 1.8 and 1.9 are still open), to
have their results at the mentor meeting of 23 November. They need nothing from Steps 1.8 and 1.9. They use
the specification of Phase 1 as it stood that day (calendar timing, eligibility control, grid -1 to 5,
five-implicate rule), which the mentor has not yet confirmed; "What depends on the mentor's answers" at the
end of each section says what would be rerun.

How to reproduce, after the Phase 1 searches: `python code/02_analysis/19_age_profiles.py search` (the
lambda pair of each two-period model; about five minutes), `... 19_age_profiles.py replicates --jobs 2` and
`... 20_strength.py replicates --jobs 2` (999 fits each for 14 pooled and 4 subsample specs; about 25 minutes
on two cores; `--budget 120` stops after two minutes and the next call goes on), `... 20_strength.py grid`,
then Stata (`run_stata_phase2.bat`, or `run_stata_tables.bat` for everything), then for each script
`python`, `compare` and `table`.

## Step 2.1. Period-specific age profiles against the common profile (23 Nov 2026)

The question (mentor question B1): should the experience effect be estimated with a separate age profile
before and after 2008? With one common profile, part of what identifies the slope is "how much did this
age's experienced return change between the two periods". Anything else that moved participation by age
after 2008 (automatic enrolment raising the young, for example) has the same form and biases the slope.
Period-specific profiles absorb any such one-off shift; the slope then rests on wave-to-wave changes within
each period, at the cost of precision.

The model: one participation probit on the pooled sample with a slope on the experienced return before 2008
and another after, common control coefficients and year effects, and four versions of the age profile:
common (one set of age dummies); common plus a linear tilt in age after 2008 (one parameter); period-specific
(a second set of age dummies after 2008, 50 parameters); and the two subsamples of Phase 1, where every
control coefficient differs by period as well. Each at three settings of lambda: the pooled choice in both
periods (1.1; same units), each period at the lambda its subsample chooses (1.2 and 2.2; the same pair in
every row, so only the profile differs), and the pair each model chooses itself.

- Code: `code/lib/twoperiod.py` (design, fits, the alternating search; known-truth tests in
  `tests/test_twoperiod.py`: on simulated data with a post-2008 shift in the age profile, the common profile
  is biased and the period-specific one recovers the slopes); `twoperiod_terms` and `twoperiod_fit` in
  `code/lib/estimate.do`; `code/02_analysis/19_age_profiles.py` and `.do`.
- Numbers: `output/tables/age_profiles.md`, `age_profiles.csv` (Stata), `age_profiles_python.csv`; the lambda
  pairs are the rows `two_common`, `two_tilt`, `two_period` of `lambda_choice.csv` and `lambda_profile.csv`;
  replicate estimates in `replicate_draws_two.csv`.
- Standard errors: the replicate-weight recipe of Step 1.4 (999 fits of each row on implicate 1, plus the
  imputation variance). Stata re-estimates the first three replicates of every row as its check.
- Check: 120 rows, largest difference between Stata and Python 5e-06 (23 Nov).

### The two slopes under each age profile

Coefficient (replicate standard error); p: test that the two slopes are equal.

| Lambda before, after | Age profile | Before 2008 | After 2008 | After minus before | p | Log-likelihood | Parameters |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1.1, 1.1 | Common | 9.356 (2.192) | 0.565 (4.815) | -8.790 (6.104) | 0.152 | -21142.54 | 98 |
| 1.1, 1.1 | Common plus tilt | 10.112 (2.222) | 4.169 (4.926) | -5.943 (6.133) | 0.334 | -21140.07 | 99 |
| 1.1, 1.1 | Period-specific | 9.971 (2.317) | -1.516 (7.922) | -11.487 (8.442) | 0.176 | -21110.53 | 148 |
| 1.1, 1.1 | Two subsamples | 9.784 (2.288) | -1.734 (8.089) | -11.518 (8.585) | 0.182 | -21071.40 | 161 |
| 1.2, 2.2 | Common | 9.011 (2.087) | 1.340 (2.565) | -7.671 (3.838) | 0.047 | -21142.87 | 98 |
| 1.2, 2.2 | Common plus tilt | 10.074 (2.114) | 7.848 (3.049) | -2.226 (4.057) | 0.583 | -21137.68 | 99 |
| 1.2, 2.2 | Period-specific | 10.194 (2.286) | 8.459 (3.293) | -1.735 (4.103) | 0.673 | -21107.89 | 148 |
| 1.2, 2.2 | Two subsamples | 10.016 (2.256) | 8.610 (3.402) | -1.406 (4.178) | 0.737 | -21068.70 | 161 |
| 1.0, 2.5 | Common, at the pair it chooses | 9.077 (2.089) | 2.008 (2.216) | -7.069 (3.425) | 0.040 | -21142.16 | 98 |

The tilt and the period-specific model choose the pair 1.2 and 2.2 themselves, so their own rows are the
second block.

1. **The pre-2008 slope does not depend on the age profile.** It is 9.0 to 10.2 in every row, with a standard
   error of 2.1 to 2.3. The replication result is not at risk from this choice.
2. **The post-2008 slope does, and with it the only evidence of a fall.** At the lambdas the two periods
   choose, the common profile gives 1.340 (2.565) after 2008 and a fall of -7.671 (3.838), p = 0.047; at the
   pair the common-profile model chooses for itself, -7.069 (3.425), p = 0.040. Let the age profile tilt
   after 2008, with one parameter, and the post-2008 slope is 7.848 (3.049) and the fall -2.226 (4.057),
   p = 0.583; with period-specific profiles 8.459 (3.293) and -1.735 (4.103), p = 0.673. So the one
   specification in which the effect "weakened significantly" is the one that is exposed to a shift in which
   ages hold stocks, and the direction is the one the plan derived: the common profile pulls the post-2008
   slope down. The other reading cannot be excluded: if nothing but experience moved the age profile, the
   common profile is right and the period-specific one discards the variation that shows the fall. The data
   cannot tell a weaker experience effect from a one-off shift in which ages hold stocks, and that is the
   reason not to claim the fall.
3. **The age profile appears to have tilted after 2008.** The tilt is -0.0445 (0.0176) per ten years of age
   at the lambdas 1.2 and 2.2 (t = -2.53), and -0.0257 (0.0150) at the common lambda (t = -1.71): after 2008
   the old participate less, relative to the young, than before. The log-likelihood rises by 5.2 for that one parameter (2.5 at the
   common lambda). The joint test of all 50 post-2008 age dummies does not reject (F(50, 28999) = 0.87,
   p = 0.72): the movement is a tilt, not a change of shape, and 50 dummies spread it too thinly to see.
4. **At one common lambda of 1.1 the profile does not help**, because there the problem is different: at
   middle lambdas the experienced return hardly varies across ages in 2010-2019 (Step 0.6, decision 58), and
   the post-2008 slope is not identified whatever the profile: 0.565 (4.815) common, -1.516 (7.922)
   period-specific. No row of the first block is near significance.
5. **The price of period-specific profiles is small where it matters.** The standard error of the post-2008
   slope rises from 2.565 to 3.293 at lambda 2.2 (by 28 per cent) and from 4.815 to 7.922 at 1.1. The
   pre-2008 standard error rises by under 10 per cent.
6. **Phase 1 already used the period-specific specification.** The two subsamples of Phase 1 are the
   period-specific model with the control coefficients freed as well, and give the same slopes (10.016 and
   8.610 against 10.194 and 8.459). The data prefer freeing the controls (39 log points for 13 parameters).
   So adopting period-specific profiles changes no Phase 1 number: it gives the reason for the split.
7. **Which lambda the post-2008 data choose also depends on the profile.** With the common profile every
   lambda from -1.0 to 5.0 is within 1.92 of the best after 2008; with the tilt the set is 1.2 to 4.5; with
   period-specific profiles it is the three pieces of the split sample (-1.0 to -0.6; 0.4 to 0.9; 1.4 to
   4.9). Before 2008 the set is 0.7 to 1.3 or 0.9 to 1.5 in every model.

Every standard error in this table holds lambda fixed. After 2008 that understates the uncertainty: in the
bootstrap of Step 1.4, with the search redone in each draw, the 95% interval of the post-2008 slope is -24.58
to 19.77 and that of the difference -35.72 to 10.32. Point 2 is therefore a statement about which
specification produces a significant fall, not a claim that there is none.

### What depends on the mentor's answers

- **B1 (this step).** Proposed: period-specific profiles (in practice the two subsamples) as the main
  specification, the common profile as a robustness row, with the tilt reported. If the mentor prefers the
  common profile as the main one, the headline becomes the 1.0, 2.5 row, and Phase 3 (wave-by-wave slopes)
  would use a common profile.
- **Calendar timing, pension control, lambda rule, grid (A3, B2, B12, B9).** Any change reruns the Phase 1
  searches, then `19_age_profiles.py search`, the replicate loops and the Stata scripts (about 45 minutes).

## Step 2.2. Strength at a fixed lambda (23 Nov 2026)

The question (mentor question A3(d)): holding the shape of memory fixed, is the experience effect weaker
after 2008? A slope is measured in units of the experienced return, and those units depend on lambda, so
slopes at different lambdas cannot be compared. Two comparisons that can be made: the two slopes at one
common lambda, and a standardised effect that is in percentage points of participation whatever the lambda.

- Code: `code/02_analysis/20_strength.py` and `.do`; `fixed_lambdas` in `config/config.do` (0, 1 and 2.5, the
  plan's values, besides the pooled choice); `coef_and_ame` in `code/lib/replicate.py`.
- Numbers: `output/tables/strength.md`, `strength.csv` (Stata), `strength_python.csv`; `strength_grid.csv`
  (ratio of marginal effect to coefficient and spread of the experienced return at every lambda);
  replicate estimates in `replicate_draws_two.csv` and `replicate_draws_ame.csv`.
- Check: 75 rows, largest difference between Stata and Python 2e-07 (23 Nov).

### The two slopes at one lambda

Two-period model of Step 2.1. Coefficient (replicate standard error).

| Lambda | Age profile | Before 2008 | After 2008 | After minus before | t | p |
| --- | --- | --- | --- | --- | --- | --- |
| 1.1 (pooled choice) | Common | 9.356 (2.192) | 0.565 (4.815) | -8.790 (6.104) | -1.44 | 0.152 |
| 1.1 (pooled choice) | Period-specific | 9.971 (2.317) | -1.516 (7.922) | -11.487 (8.442) | -1.36 | 0.176 |
| 0.0 | Common | 1.588 (0.931) | -2.970 (1.569) | -4.558 (1.701) | -2.68 | 0.008 |
| 0.0 | Period-specific | 1.327 (1.032) | -0.245 (1.772) | -1.572 (1.841) | -0.85 | 0.394 |
| 1.0 | Common | 9.384 (2.179) | 0.194 (4.868) | -9.190 (6.087) | -1.51 | 0.134 |
| 1.0 | Period-specific | 9.573 (2.323) | -6.227 (7.986) | -15.800 (8.425) | -1.88 | 0.064 |
| 2.5 | Common | 2.648 (1.470) | 3.680 (2.237) | 1.032 (3.036) | 0.34 | 0.734 |
| 2.5 | Period-specific | 4.120 (1.526) | 7.089 (2.802) | 2.970 (3.349) | 0.89 | 0.376 |

1. **With period-specific profiles, equal strength is not rejected at any of the four lambdas** (p = 0.064 to
   0.394), and the sign of the change depends on the lambda: a fall at 0, 1.0 and 1.1, a rise at 2.5.
2. **The one rejection is the thesis specification.** With a common age profile and lambda = 0 the fall is
   -4.558 (1.701), p = 0.008. Lambda = 0 after 2008 and a common profile are what the thesis had; with
   period-specific profiles the same lambda gives -1.572 (1.841), p = 0.394. This is point 2 of Step 2.1 at
   another lambda.
3. So a test of strength at a fixed lambda does not settle the question: its answer is the choice of lambda,
   and after 2008 the data do not make that choice (decisions 69 and 92).

### The standardised effect

The difference in participation between a household at the 90th and one at the 10th percentile of
experienced returns: average marginal effect times the gap between those percentiles, in each subsample
(the calculation behind the thesis's "8.1 percentage points"). "Within waves" measures the experienced
return from its mean in the survey wave: the year effects absorb differences between waves, so this is the
spread the slope is estimated from. Replicate standard errors, lambda fixed.

| Lambda | Period | Average marginal effect | Spread, p90 - p10 | Standardised effect, points | Spread within waves | Within waves, points |
| --- | --- | --- | --- | --- | --- | --- |
| 1.2 (its own) | Before 2008 | 2.799 (0.622) | 0.0332 | 9.3 (2.1) | 0.0146 | 4.1 (0.9) |
| 2.2 (its own) | After 2008 | 2.141 (0.843) | 0.0212 | 4.5 (1.8) | 0.0102 | 2.2 (0.9) |
| | After minus before | | | -4.8 (2.8), p = 0.090 | | -1.9 (1.3), p = 0.136 |
| 1.1 (pooled choice) | Before 2008 | 2.734 (0.631) | 0.0317 | 8.7 (2.0) | 0.0141 | 3.8 (0.9) |
| 1.1 (pooled choice) | After 2008 | -0.432 (2.009) | 0.0123 | -0.5 (2.5) | 0.0064 | -0.3 (1.3) |
| | After minus before | | | -9.2 (3.3), p = 0.006 | | -4.1 (1.6), p = 0.013 |

With the lambda searched in every draw of the Step 1.4 bootstrap (1,000 draws; 95% percentile intervals, in
points):

| | Before 2008 | After 2008 | After minus before | Share of draws with a smaller effect after 2008 |
| --- | --- | --- | --- | --- |
| Standardised effect | 5.0 to 14.5 | -7.4 to 9.3 | -19.0 to 1.8 | 0.943 |
| Within waves | 2.3 to 6.2 | -4.8 to 4.6 | -9.6 to 1.0 | 0.905 |

4. **The standardised effect is about half as large after 2008**: 9.3 points before, 4.5 after, at each
   period's own lambda (4.1 and 2.2 within waves). With lambda fixed the difference is -4.8 (2.8), p = 0.090.
5. **With the uncertainty about lambda included it is not established**: the interval of the difference is
   -19.0 to 1.8 points, and the post-2008 effect itself is not distinguishable from zero (-7.4 to 9.3). But
   94.3% of the draws show a smaller effect after 2008 (90.5% within waves), against 67.4% for the
   coefficients at each period's own lambda and 85.7% at a common lambda (Step 1.4). In the one metric that
   can be compared across lambdas, the evidence leans more clearly towards a weaker effect than the
   coefficients suggested.
6. **Most of the fall is in the spread of experience, not in the response to it.** At their own lambdas the
   average marginal effect is 2.799 before and 2.141 after (a fall of 24 per cent, well inside its standard
   error), while the gap between the 90th and 10th percentiles of the experienced return falls from 0.0332
   to 0.0212 (36 per cent; 30 per cent within waves). Households of different ages simply had more similar
   return histories in 2010-2019 than in 1989-2007, at any lambda (at 1.1 the gap falls from 0.0317 to
   0.0123). "Experience explains less of who holds stocks after 2008" and "households respond less to
   experience after 2008" are different statements; the data lean towards the first and are silent on the
   second.
7. At the pooled lambda of 1.1 the standardised difference is "significant" (-9.2 (3.3), p = 0.006) although
   the coefficients are not (-11.518 (8.585)). The reason is point 6: the post-2008 spread at that lambda is
   so small that even an imprecise coefficient translates into a tightly estimated effect near zero. It is
   conditional on lambda = 1.1 after 2008, which the data do not support over other values; the bootstrap
   rows are the ones to read.

The bootstrap rows rebuild the standardised effect of each draw from its coefficient, with the ratio of
marginal effect to coefficient and the spread taken from the full sample at the lambda the draw chose. The
ratio is the weighted mean of the normal density at the fitted index; on the full sample it is 0.280 before
2008 and 0.249 after at every lambda of the grid, so using the full-sample value loses little.

### Answer proposed for A3(d)

Did strength or shape change after 2008, or can the data not tell? On the corrected data:

- **Shape: the data cannot tell.** After 2008 lambda is not pinned down (Step 1.3, the bootstrap, and point 7
  of Step 2.1). The test of shape against simulated noise (Step 2.3) is still to run; nothing so far
  suggests it will reject.
- **Strength per unit of experience: no evidence of a change** once the age profile may differ by period
  (p = 0.064 to 0.394 at fixed lambdas; sign depends on lambda).
- **Standardised effect: probably smaller, not established** (about half; 94% of bootstrap draws; interval
  -19.0 to 1.8 points), and mostly because experienced returns differ less across households after 2008.

So the paper's first question should indeed be "which dial moved, or can the data not tell", and the honest
current answer is "experience probably explains less of participation after 2008, but neither a weaker
response nor a change in memory can be shown".

### What depends on the mentor's answers

- **A3(d).** If the mentor agrees, Step 1.8 rewrites the abstract and Section 6 around this reading.
- **B1.** The fixed-lambda table shows both profiles; the standardised effect uses the two subsamples.
- **Specification (A3, B2, B9, B12).** As for Step 2.1; the bootstrap rows also need the 1,000-draw bootstrap
  of the new specification (two and a half hours on 12 processes).
