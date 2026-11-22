# Phase 1 results (plan Section 3)

One section per plan step, in the order the steps were done. The bridge table (`docs/bridge_table.md`) ends
with the corrected data at the thesis lambdas; this file continues from there. Numbers are written by code
into `output/tables/`; this file only comments on them. Every table is computed twice, in Stata (the numbers
that are reported) and in Python (the check), and the two are compared row by row.

How to reproduce: double-click `run_stata_tables.bat` (build, tests, then `code/02_analysis/1x_*.do`; log
`output/logs/run_tables.log`), then for each step `python code/02_analysis/<script>.py python`, `compare`
and `table`.

## Step 1.1. Rubin's rules for every test (22 Nov 2026)

What changed: the tests of thesis Tables 6 and 9 were Wald tests on implicate 1 alone. They are now computed
on all five implicates and combined: a single difference with Rubin's rules (the difference and its variance
within each implicate, from that implicate's covariance matrix), a joint test with the D1 statistic of Li,
Raghunathan and Rubin (1991). Data, specification and lambda are those of the last bridge row (corrected
data, thesis lambdas; `lambda_rule = thesis`).

- Code: `code/02_analysis/11_tests.do` and `11_tests.py`; `rubin_contrast` in `code/lib/rubin.do`,
  `rubin_wald` in `code/lib/rubin.py`, each with a hand-worked test.
- Numbers: `output/tables/tests_rubin.md` (table), `tests_rubin.csv` (Stata), `tests_rubin_python.csv`.
- Check: 78 rows, largest difference between Stata and Python 4e-06.

### Gains and losses (thesis Table 6), pooled, lambda 1.0

| | Gains | Losses | Gains minus losses | Test of equality |
| --- | --- | --- | --- | --- |
| Thesis as printed | 8.056 (3.142) | 7.869 (4.608) | 0.187, no standard error | chi2 = 0.024, p = 0.876, implicate 1 |
| Corrected data, thesis method | 7.735 (3.158) | 7.335 (4.622) | 0.400 | chi2 = 0.001, p = 0.979, implicate 1 |
| Corrected data, Rubin (Step 1.1) | 7.735 (3.158) | 7.335 (4.622) | 0.400 (6.753) | t = 0.06, p = 0.953; 95% interval -12.86 to 13.66 |

- The standard error of the difference is 6.75, well above the lower bound of 1.46 that the plan derived
  (Step 0.5), so the impossible chi-squared of the thesis is gone.
- **The interval is wide.** Each coefficient is about 7.5 and the interval for their difference runs from
  -12.9 to 13.7. By the plan's rule the text should say "no evidence of asymmetry, but moderate asymmetry
  cannot be ruled out". It is not a precise zero: a loss coefficient twice the gain coefficient is inside
  the interval.
- Both zero: F = 7.95 on (2, 721), p = 0.0004 (thesis: chi2 = 21.72 on implicate 1).
- Before 2008 the picture is the same with a wider interval: 0.310 (10.804), -20.9 to 21.5.
- After 2008 at lambda 1.0 the split is not informative: gains -33.7 (17.8), losses 8.6 (12.9). This is the
  same problem as in the account split (decision 58): under calendar timing the experienced return at middle
  lambdas hardly varies across ages in 2010-2019. Step 1.3 re-estimates this row at the lambda the sample
  chooses.

### Step function (thesis Table 9)

| Sample | Pieces | Thesis: chi2 on implicate 1 (p) | Corrected data, same method | Step 1.1: D1 F (df), p |
| --- | --- | --- | --- | --- |
| Pooled | 2 | 11.14 (0.001) | 7.38 (0.007) | 8.19 (1, 3530), 0.004 |
| Pooled | 3 | 13.66 (0.001) | 8.07 (0.018) | 4.50 (2, 269), 0.012 |
| Pooled | 4 | 17.97 (0.000) | 14.19 (0.003) | 4.90 (3, 4494), 0.002 |
| Before 2008 | 2 | 6.93 (0.008) | 5.59 (0.018) | 6.78 (1, 2101), 0.009 |
| Before 2008 | 3 | 9.17 (0.010) | 6.30 (0.043) | 3.53 (2, 410), 0.030 |
| Before 2008 | 4 | 11.06 (0.011) | 9.05 (0.029) | 3.41 (3, 2845), 0.017 |
| After 2008 | 2 | 7.37 (0.007) | 2.95 (0.086) | 4.00 (1, 453), 0.046 |
| After 2008 | 3 | 2.25 (0.324) | 1.44 (0.488) | 1.09 (2, 148), 0.341 |
| After 2008 | 4 | 8.46 (0.037) | 5.93 (0.115) | 2.68 (3, 528), 0.046 |

- Pooled and before 2008, equal weights on all pieces are rejected in every specification and the
  coefficients rise from the earliest piece to the most recent one (pooled thirds: 0.73, 1.95, 2.73). The
  thesis conclusion stands, with larger p-values (0.002 to 0.030) than the thesis printed.
- After 2008 the thirds show no pattern (0.34, -0.39, 0.31; p = 0.34), as in the thesis. The halves and the
  quarters reject equality at about 5%, the quarters without a monotonic pattern. Nine tests are reported,
  so a p-value of 0.046 is weak evidence. The thesis sentence that the collapse of monotonicity
  "independently corroborates the structural break" is too strong for these numbers (Step 1.8).
- Most of the move from the thesis numbers comes from the corrected data (the timing fix), not from
  combining the implicates: compare the second and third columns.

## Step 1.2. Log-likelihoods on normalised weights (22 Nov 2026)

What changed: the weights. The build now carries `wgt_norm`, the SCF weight divided by its mean on the pooled
sample of implicate 1 (one constant; the same numbers in every subsample and implicate). A log-likelihood is
then on the scale of one dataset of N households, and a difference between two models is in log points. The
thesis used population-scale weights, on which every log-likelihood is about 4,300 times larger, and read
the gaps between weighting forms as a percentage of the level, which has no meaning.

- Code: `code/02_analysis/10_lambda_search.py` (grid searches, Python), `12_likelihoods.do` and
  `12_likelihoods.py`; `wgt_norm` in `code/01_build/02_clean_scf.do`.
- Numbers: `output/tables/likelihoods.md`, `likelihoods.csv` (Stata), `likelihoods_python.csv`;
  `lambda_profile.csv` and `lambda_choice.csv` (every grid point; the chosen parameters).
- Check: 10 rows, largest difference between Stata and Python 5e-06. The grid search gives the same
  file whether the experienced returns come from the Stata build or are rebuilt in Python.

### Weighting forms (thesis Table 10)

Each form at the parameter that is best on implicate 1 (the thesis rule; Step 1.3 changes the rule).
Gap = log-likelihood minus that of the best form in the same sample, in log points.

| Sample | Form | Thesis: parameter | Thesis: gap / 4,300 | Now: parameter | Gap, implicate 1 | Gap, mean of five implicates |
| --- | --- | --- | --- | --- | --- | --- |
| Pooled | Power | 1.0 | 0 | 0.8 | 0 | 0 |
| Pooled | Exponential | 0.15 | -6.6 | 0.105 | -5.06 | -6.35 |
| Pooled | Hyperbolic | 1.10 | -10.5 | 0.20 | -7.25 | -9.00 |
| Before 2008 | Power | 1.2 | 0 | 1.0 | 0 | 0 |
| Before 2008 | Exponential | 0.15 | -7.4 | 0.095 | -4.14 | -5.86 |
| Before 2008 | Hyperbolic | 1.80 | -7.8 | 0.15 | -5.79 | -7.78 |
| After 2008 | Power | 0.0 | -0.5 | 2.5 | 0 | 0 |
| After 2008 | Exponential | 0.15 | 0 | 0.000 (edge) | -0.77 | -1.95 |
| After 2008 | Hyperbolic | 0.15 | -0.4 | 0.30 | -0.72 | -1.95 |

- **Pooled and before 2008 the power form fits best, by 4 to 9 log points.** With the same number of
  parameters in each model, a gap above 5 is conventionally strong support (Burnham and Anderson). The thesis
  sentence that the three forms are "statistically indistinguishable" is not what these gaps say for the two
  larger samples: the power form is preferred, clearly over the hyperbolic form and by a smaller margin over the
  exponential one. After 2008 the three forms cannot be told apart (gaps below 2).
- **The scale to read is the mean over the five implicates, not their sum.** The five implicates are five
  versions of nearly the same data, so a gap on the sum is about five times the gap on one dataset. This also
  applies to decision 57: after 2008 the lambda = 0 peak is 9.7 log points below the lambda = 2.5 peak on the
  sum, which is 1.95 on the scale of one dataset (0.77 on implicate 1).
- Even the mean overstates the evidence somewhat. The weights are not frequency weights: by Kish's formula the
  weighted sample is worth about 68% of its size (65% before 2008, 75% after). The gaps are a guide, not a test.
- **The exponential grid had to change.** The thesis searched rho on 0 to 2 in steps of 0.05. With heads aged
  25 or more, exponential weights put nearly all the weight on the same recent years for everyone: the share of
  the variance of A left within a survey wave is 7% at rho = 0.05, 0.02% at 0.15 (the thesis optimum) and
  0.001% at 0.20; beyond that the year effects absorb A and the probit cannot be fitted. The grid is now 0 to
  0.2 in steps of 0.005 (`exp_*` in `config/config.do`). The exponential coefficient (29.4) is large because A
  has so little spread under this form; it is not comparable with the power coefficient.
- The hyperbolic optimum moved from 1.10 to 0.20 with the corrected data (mostly the timing fix).
- A Vuong test for each pair of forms (optional in the plan) has not been added.

### Split statistic (thesis footnote 6)

2 x (best log-likelihood before 2008 + best after 2008 - best pooled), power form:

| | Statistic | Basis |
| --- | --- | --- |
| Thesis as printed | 162.01 | no weights, implicate 1, pooled model at lambda 0.6 (audit, problem 5) |
| Step 1.2, implicate 1 | 163.76 | normalised weights, each sample at its best lambda on implicate 1 |
| Step 1.2, mean of five implicates | 172.27 | the same on each implicate, averaged |

The split model has 64 more parameters. The statistic stays descriptive: with survey weights it is a
pseudo-likelihood, and lambda is searched, so no chi-squared distribution applies. That the weighted number
is close to the thesis number is a coincidence (the thesis one was unweighted). Phase 2 replaces it with a
test of shape against simulated noise; the text keeps it only as a description (Step 1.8).

## Step 1.3. One rule for lambda, on the grid from -1 to 5 (22 Nov 2026)

What changed: (a) the grid, from 0-5 to -1-5 in steps of 0.1 (`lambda_min`, `lambda_n`); (b) the rule. The
thesis chose lambda four ways (implicate 1 in the main tables, the summed likelihood in the bootstrap, fixed
values elsewhere). Now every table uses, for its own outcome and sample, the grid point with the highest
log-likelihood summed over the five implicates (`lambda_rule = sum5`; `lambda_choice` in Stata,
`chosen_lambda` in Python, both reading `output/tables/lambda_choice.csv`). The tables of Steps 1.1 and 1.2
were re-run under the new rule; their files in `output/tables/` are the new versions and the sections above
describe the versions under the thesis lambdas (commits `0613344` and `472b20e`).

- Code: `code/02_analysis/10_lambda_search.py` (the searches: 61 grid points x 5 implicates x 3 samples for
  participation, taxable and retirement participation), `13_lambda_rule.do` and `13_lambda_rule.py`.
- Numbers: `output/tables/lambda_rule.md`, `lambda_rule.csv` (Stata), `lambda_rule_python.csv`,
  `lambda_profile.csv` (every grid point).
- Check: 36 rows, largest difference between Stata and Python 5e-06; Stata confirms that each chosen lambda
  beats both neighbours on the grid; tests of Steps 1.1 and 1.2 re-run, 78 and 10 rows, 2e-06 and 4e-06.
  Gate 0 still passes: the thesis lambdas are found by value on the wider grid.
- One deliberate exception: the gains-and-losses table uses the lambda that the participation probit of the
  same sample chooses (not a search of its own), so that the symmetric model is the nested null.
  Risky share and risk tolerance are not searched yet (Step 1.6).

### Participation and the account split

Coefficient on the experienced return (standard error). "Within 1.92": grid points whose log-likelihood, as
the mean over the five implicates, is within 1.92 of the best: a rough 95% set (Step 2.6 does this properly).

| Outcome | Sample | Thesis lambda | Coefficient there | Chosen lambda | Coefficient there | Within 1.92 |
| --- | --- | --- | --- | --- | --- | --- |
| Participation | Pooled | 1.0 | 7.601 (1.904) | 0.9 | 7.687 (1.927) | 0.7 to 1.2 |
| Participation | Before 2008 | 1.2 | 9.239 (2.688) | 1.1 | 9.172 (2.671) | 0.8 to 1.5 |
| Participation | After 2008 | 0.0 | 2.140 (2.867) | 2.5 | 7.867 (4.305) | -1.0 to -0.1; 0.6 to 0.9; 1.4 to 5.0 |
| Taxable | Pooled | 1.0 | 2.024 (1.876) | 0.5 | 2.313 (1.718) | -1.0 to 5.0 |
| Taxable | Before 2008 | 1.0 | 5.307 (2.540) | 0.7 | 5.207 (2.342) | 0.1 to 1.3 |
| Taxable | After 2008 | 1.0 | -3.210 (10.767) | 2.0 | 10.956 (5.925) | -1.0 to -0.8; 0.2 to 0.8; 1.3 to 4.8 |
| Retirement | Pooled | 1.0 | 5.445 (2.007) | 1.2 | 5.394 (1.945) | 0.8 to 2.0 |
| Retirement | Before 2008 | 1.0 | 6.256 (2.875) | 1.3 | 6.875 (2.921) | 0.8 to 1.9 |
| Retirement | After 2008 | 1.0 | -13.631 (12.061) | -0.9 | 0.782 (0.499) | -1.0 to 5.0 |

The "thesis lambda" column is the last row of the bridge table, reproduced here by the new code.

1. **Pooled and before 2008, the wider grid changes nothing.** Lambda is 0.9 and 1.1, the same as on the 0-5
   grid, with sets of 0.7-1.2 and 0.8-1.5. Negative lambda is far from the best (10 to 11 log points below on
   the scale of one dataset). The replication result is stable.
2. **After 2008 lambda is not pinned down at all.** The participation log-likelihood has three peaks (-0.6,
   0.8 and 2.5) within 1.8 log points of each other, and the rough 95% set covers most of the grid from -1 to
   5. Lambda = 0, the thesis value, is 1.95 below the best. The coefficient goes with the lambda: 7.87 (4.31)
   at 2.5, 2.14 (2.87) at 0. So the data after 2008 neither show that the shape of memory changed nor that it
   stayed the same, and the size of the post-2008 coefficient cannot be read without fixing lambda. This is
   decision 57 again, now on the wider grid and on the right scale; Phase 2 (Steps 2.2, 2.3 and 2.6) is the
   test.
3. **The wider grid did not find a boundary problem to fix.** The plan widened the grid because a third of
   the thesis bootstrap draws after 2008 sat at lambda = 0. On the corrected data the post-2008 optimum is
   interior (2.5) for participation; the lower region is simply as good as the rest. Only retirement
   participation after 2008 chooses a negative lambda (-0.9, one step from the edge), on a log-likelihood
   that is flat across the whole grid (every grid point within 1.92).
4. **Account split (thesis Tables 7 and 8).** Before 2008: taxable 5.21 (2.34) at lambda 0.7, retirement
   6.88 (2.92) at 1.3; similar sizes, as in the thesis. After 2008 the two outcomes choose very different
   lambdas (2.0 and -0.9) on flat likelihoods, and their coefficients (10.96 (5.93) and 0.78 (0.50)) are in
   different units, because the spread of A across households depends on lambda. They must not be compared
   as they stand. The comparison the plan wants (Step 5.4) needs one lambda for both, or the standardised
   effect of Step 2.2. Pooled taxable participation does not identify lambda either (whole grid within 1.92).

### Gains and losses at the chosen lambdas (the Step 1.1 table, re-run)

| Sample | Lambda | Gains | Losses | Gains minus losses | 95% interval |
| --- | --- | --- | --- | --- | --- |
| Pooled | 0.9 | 7.600 (3.019) | 7.875 (4.659) | -0.275 (6.588) | -13.21 to 12.66 |
| Before 2008 | 1.1 | 9.215 (3.936) | 9.048 (8.244) | 0.167 (10.693) | -20.80 to 21.13 |
| After 2008 | 2.5 | 24.058 (18.863) | 5.372 (4.873) | 18.687 (20.694) | -21.92 to 59.29 |

Same reading as in Step 1.1: point estimates almost equal pooled and before 2008, with intervals too wide
to call the difference a precise zero; nothing can be said after 2008. The step-function table does not
depend on lambda and is unchanged.

### Weighting forms at the five-implicate optimum (the Step 1.2 table, re-run)

Gaps to the power form, mean of five implicates: exponential -6.48 pooled, -5.94 before 2008; hyperbolic
-9.28 and -7.91. After 2008 the exponential and the hyperbolic form both choose parameter 0 (equal weights,
at the edge of their grids) and sit 1.95 below the power form at lambda 2.5. Split statistic: 171.97 (mean of
five), 163.95 (implicate 1), 64 extra parameters.

### What depends on the mentor's answers

- **Lambda rule (question B12).** Everything above uses the five-implicate rule. If the mentor prefers
  another rule, `lambda_rule` is one switch and the searches already record the implicate-1 choice.
- **Negative lambda (B9).** The grid to -1 is in place; it matters only for the post-2008 samples, where it
  widens the set of lambdas the data cannot reject. Dropping it is `lambda_min 0`, `lambda_n 51`.
- **Calendar timing (A3).** All of Phase 1 so far is under calendar timing (decision 36). Under the thesis
  timing the same code runs from `profile_reteq`; nothing has been estimated there beyond the bridge.

## Step 1.5. Plan eligibility as the pension control (22 Nov 2026)

What changed: the controls. The thesis controlled for holding an account-type employer plan
(`has_dc_pension`, the extract's THRIFT > 0). Most such accounts hold equity, so the control is partly the
outcome. The main specification now controls for eligibility instead: `plan_eligible` = the head or the
spouse is in a plan on the current job (X4135, X4735 = 1) or is eligible for the employer's plan (X4137,
X4737 = 1). Defined-benefit coverage (`has_db_pension`) stays in every specification. The switch is
`pension_control` in `config/config.do` (`thesis`, `eligibility`, `offered`, `none`); Gate 0 and the bridge
table keep the thesis control whatever it says. Under `eligibility` and `none`, `pct_liq_in_dc` (retirement
equity over liquid assets, a control of the thesis risky-share and risk-tolerance regressions) is dropped
too, for the same reason (Step 1.6).

- Code: `plan_eligible` and `plan_offered` in `code/01_build/02_clean_scf.do` (from the full public files);
  `pension_controls` in `code/lib/estimate.do`, `PENSION_CONTROLS` in `code/lib/analysis_data.py`;
  `code/02_analysis/14_pension_control.do` and `.py`; searches `part_thesis`, `part_offered`, `part_none` in
  `10_lambda_search.py`. For 2022 and 2025 the questions are not on the whitelist: they are read only by the
  sealed part of the build.
- Numbers: `output/tables/pension_control.md`, `pension_control.csv` (Stata), `pension_control_python.csv`.
- All searches and the tables of Steps 1.1 to 1.3 were re-run under the new control; their files in
  `output/tables/` are the new versions, and the sections above describe the versions under the thesis
  control (commits `0613344`, `472b20e`, `fec3991`).

### The variables

| Wave | Defined-benefit coverage | Holds an account plan | In a plan or eligible | Employer offers a plan |
| --- | --- | --- | --- | --- |
| 1989 | 49.9% | 24.7% | 52.3% | 56.8% |
| 1998 | 36.0% | 38.2% | 55.8% | 59.8% |
| 2007 | 32.9% | 40.6% | 56.0% | 59.3% |
| 2019 | 29.2% | 37.3% | 51.0% | 53.8% |

Holding rose by 16 points from 1989 to 2007; eligibility moved within 51% to 57% in every wave. Every
household that holds an account plan is eligible (no exception in 222,368 rows); 17.5% of households are
eligible without holding one (pooled, implicate 1). "Employer offers a plan" adds those who are not yet
eligible. The SCF asks about "any such plans", so eligibility for an account plan cannot be told from
eligibility for a defined-benefit plan among those not in a plan (`docs/scf_codebook_check.md`).

### Participation under each pension control

Coefficient on the experienced return (standard error), five implicates, Rubin's rules. "Main lambda": the
lambda the main specification chooses (1.1 pooled, 1.2 before 2008, 2.2 after), so only the control differs
between rows. "Own lambda": what each specification chooses itself.

| Pension control | Sample | At the main lambda | Own lambda | Coefficient there | Coefficient on the control |
| --- | --- | --- | --- | --- | --- |
| Holds an account plan (thesis) | Pooled | 7.353 (1.875) | 0.9 | 7.687 (1.927) | 1.699 (0.030) |
| | Before 2008 | 9.239 (2.688) | 1.1 | 9.172 (2.671) | 1.569 (0.036) |
| | After 2008 | 9.064 (5.058) | 2.5 | 7.867 (4.305) | 1.919 (0.051) |
| **In a plan or eligible (main)** | Pooled | 7.735 (1.758) | 1.1 | 7.735 (1.758) | 0.964 (0.023) |
| | Before 2008 | 10.016 (2.593) | 1.2 | 10.016 (2.593) | 0.882 (0.031) |
| | After 2008 | 8.610 (4.584) | 2.2 | 8.610 (4.584) | 1.087 (0.034) |
| Employer offers a plan | Pooled | 7.324 (1.746) | 1.1 | 7.324 (1.746) | 0.882 (0.023) |
| | Before 2008 | 9.757 (2.584) | 1.3 | 9.840 (2.578) | 0.812 (0.032) |
| | After 2008 | 7.811 (4.564) | 2.2 | 7.811 (4.564) | 0.982 (0.032) |
| No account-plan control | Pooled | 6.683 (1.704) | 1.2 | 6.607 (1.653) | |
| | Before 2008 | 10.264 (2.530) | 1.3 | 10.461 (2.522) | |
| | After 2008 | 7.147 (4.323) | 2.1 | 7.646 (4.617) | |

1. **The experience coefficient does not depend much on the pension control.** Pooled it is 6.6 to 7.7,
   before 2008 9.2 to 10.5, after 2008 7.1 to 9.1 with standard errors of 4.3 to 5.1. The thesis rows at
   their own lambdas are the Step 1.3 numbers, reproduced.
2. **Replacing holding by eligibility raises the coefficient a little, as the bad-control argument
   predicts**: at the same lambda, 7.35 to 7.74 pooled and 9.24 to 10.02 before 2008. Standard errors fall
   by 3 to 9 per cent.
3. **Dropping the control altogether lowers the pooled coefficient (6.68)**, the direction of thesis
   footnote 3 (7.99 to 6.72). So the control also absorbs something that differs by age and over time
   (the plan's reading: coverage by account plans spread fastest among the young). Eligibility absorbs it
   without conditioning on the outcome, which is the case for it as the main control.
4. The holding control fits far better (log-likelihood -17,997 against -21,144 pooled, mean of five
   implicates) and has twice the coefficient (1.70 against 0.96). That is what a control that is partly the
   outcome looks like; it is not a reason to keep it.
5. The chosen lambdas move by 0.1 to 0.3: 0.9 to 1.1 pooled, 1.1 to 1.2 before 2008, 2.5 to 2.2 after.

### Steps 1.1 to 1.3 under the new control

- **Lambda (Step 1.3).** Pooled 1.1 (within 1.92 of the best: 0.9 to 1.4), before 2008 1.2 (0.9 to 1.5),
  after 2008 2.2 (-1.0 to -0.5; 0.4 to 0.9; 1.4 to 4.9). After 2008 there are still three peaks (-1.0, 0.7
  and 2.2, within 1.7 of each other), and at lambda 0 the coefficient is -0.13 (2.60) against 8.61 (4.58)
  at 2.2. Decision 69 stands: after 2008 lambda is not pinned down, and the size of the coefficient goes
  with it.
- **Account split.** Taxable: 2.538 (1.811) at lambda 0.6 pooled, 5.481 (2.338) at 0.7 before 2008, 10.962
  (5.914) at 2.0 after. Retirement: 6.165 (1.628) at 1.5, 7.298 (2.656) at 1.5, and after 2008 -11.455
  (7.573) at 0.7 on a likelihood that is flat over the whole grid. Decision 70 stands.
- **Gains and losses (Step 1.1).** Pooled, lambda 1.1: gains 9.826 (3.123), losses 3.980 (4.410),
  difference 5.845 (6.642), 95% interval -7.20 to 18.89, p = 0.38. Under the thesis control the difference
  was -0.275 (6.588). The point estimates are now less alike, the interval is as wide as before, and the
  conclusion is the same: no evidence of asymmetry, and moderate asymmetry cannot be ruled out. "Weighted
  alike" (the title the plan suggests for the section) is stronger than these numbers; see Step 1.8. Before
  2008: 1.384 (10.014), -18.25 to 21.02. After 2008: 28.9 (18.9), not informative.
- **Step function.** Equal weights rejected pooled (F = 11.20, 6.79, 6.49 for halves, thirds, quarters; p
  from 0.0002 to 0.0012) and before 2008 (p from 0.0003 to 0.008); after 2008 p = 0.016, 0.31, 0.034.
- **Weighting forms (Step 1.2).** Gaps to the power form, mean of five implicates: exponential -11.1
  pooled and -10.4 before 2008; hyperbolic -14.5 and -11.9; after 2008 -1.4 and -2.3. The power form is
  preferred more clearly than under the thesis control (-6.5 and -9.3 pooled). Split statistic: 150.11
  (mean of five), 142.08 (implicate 1), 64 extra parameters; descriptive only.

### What depends on the mentor's answer

Question B2 (is eligibility the right control?). If the answer is no, `pension_control "thesis"` puts the
thesis control back; the searches and the Phase 1 scripts are then re-run. The table
above already shows both.

## Step 1.6. The risky share and risk tolerance (22 Nov 2026)

What changed: nothing in the data. The risky share (equity over financial assets) is observed only for
participants, so its regression is on a selected sample and no instrument for selection is at hand. It is
now reported as a description, with its interval, next to a fractional probit on all households (zeros
included; Papke and Wooldridge 1996), which does not condition on participation but mixes the two margins.
Both, and the ordered probit for risk tolerance, now have a lambda search of their own (pooled sample, as in
thesis Table 2). Controls are those of the main specification; the thesis controls (holding of an account
plan and `pct_liq_in_dc`) are the robustness rows.

- Code: `code/lib/models.py` (least squares, fractional probit, ordered probit, average marginal effects;
  tests in `tests/test_models.py` against statsmodels); searches `risky_share`, `share_all` and
  `risk_tolerance` in `10_lambda_search.py` (the ordered probit takes over two minutes: run it alone);
  `code/02_analysis/15_risky_share.do` and `.py`.
- Numbers: `output/tables/risky_share.md`, `risky_share.csv` (Stata), `risky_share_python.csv`.

| Outcome | Controls | Lambda | Coefficient | 95% interval |
| --- | --- | --- | --- | --- |
| Risky share, participants (least squares) | main | -0.6 (chosen) | -0.216 (0.101) | -0.42 to -0.02 |
| | main | 0.0 (thesis) | -0.416 (0.254) | -0.92 to 0.08 |
| | thesis | -0.6 | -0.133 (0.090) | -0.31 to 0.05 |
| | thesis | 0.0 (thesis) | -0.126 (0.232) | -0.58 to 0.33 |
| Risky share, all households (fractional probit) | main | 1.1 (chosen) | 3.903 (1.227) | 1.50 to 6.31 |
| | main | 0.0 (thesis) | -0.738 (0.649) | -2.01 to 0.54 |
| Risk tolerance (ordered probit) | main | 1.7 (chosen) | 2.560 (1.132) | 0.34 to 4.78 |
| | main | 1.5 (thesis) | 2.655 (1.192) | 0.32 to 4.99 |
| | thesis | 1.7 | 1.521 (1.132) | -0.70 to 3.74 |
| | thesis | 1.5 (thesis) | 1.581 (1.192) | -0.75 to 3.92 |

The two rows "thesis controls, thesis lambda" are the last row of the bridge table, reproduced.

1. **Risky share among participants: no positive effect, and the estimate should not be read as a test.**
   The search prefers negative lambdas (-1.0 to -0.1 are within 1.92 of the best), where the coefficient is
   small and negative; at lambdas of 1.0 to 1.5 it is +0.07 to +0.21, at the thesis lambda -0.42 (0.25).
   Malmendier and Nagel's estimates are 1.12 to 1.44 (standard errors 0.46 to 0.56; their Table VI, working
   paper version, 1968-2004, share of liquid assets): above the upper end of all four intervals for
   participants.
   So the thesis statement that this result does not replicate stands, with two cautions for the text.
   First, selection pushes this coefficient down (participants with low experienced returns are those with
   an unusually strong taste for risk), so "no effect on the intensive margin" is not shown either.
   Second, the interval at the chosen lambda ignores that lambda was searched: the interval -0.42 to -0.02
   is not evidence of a negative effect.
2. **All households, zeros included: positive.** The fractional probit chooses lambda 1.1 (the lambda of the
   participation probit), with coefficient 3.90 (1.23) and an average marginal effect of 1.07 (0.34): one
   percentage point more experienced return goes with 1.07 points more of financial assets in equity. This
   mixes participating with how much participants hold, and given point 1 it is the participation margin
   that carries it. At lambda 0 the coefficient is -0.74 (0.65), 3.3 log points worse.
3. **Risk tolerance now has the sign, the lambda and roughly the size that Malmendier and Nagel report.**
   On the corrected scale and with the main controls: 2.56 (1.13) at lambda 1.7, interval 0.34 to 4.78, with
   lambdas from 1.0 to 3.1 within 1.92 of the best. Their estimates (their Table III, working paper version,
   on the risk-aversion scale, so with the opposite sign) are 3.4 to 4.7 with lambdas of 1.4 to 1.8. With
   the thesis controls the coefficient is 1.52 (1.13): the two holding controls take up part of it. The
   thesis reported -1.33 and "the wrong sign" (audit, problem 2).
4. The Malmendier and Nagel numbers above were read from NBER working paper 14813 by an automatic reader
   and are to be checked against the published tables before they are quoted (Step 1.8).

### What depends on the mentor's answers

- **Where risk tolerance goes (question A2).** The plan moves it to an appendix. Point 3 is a reason to ask
  again: with the scale and the control corrected it is a second outcome that replicates. The table is the
  same either way; only its place in the paper changes (Step 1.8).
- **Pension control (B2).** Under the thesis controls risk tolerance is not significant and the risky share
  is closer to zero; both sets of rows are in the table.

## Step 1.7. Probit scale (22 Nov 2026)

The question: a probit fixes the error variance at one, so its coefficients are the latent coefficients
divided by the error standard deviation of the sample. If unobserved differences between households grew
after 2008, every post-2008 coefficient would shrink with no change in behaviour (Allison 1999; Williams
2009). Four checks that do not depend on the scale in the same way, on the main specification.

- Code: `code/02_analysis/16_probit_scale.do` and `.py`; `fit_hetprobit` and `average_marginal_effect` in
  `code/lib/models.py` (tests in `tests/test_models.py`).
- Numbers: `output/tables/probit_scale.md`, `probit_scale.csv` (Stata), `probit_scale_python.csv`.
- Coefficients at different lambdas are in different units (decision 70), so the two periods are compared
  at one common lambda, the pooled choice of 1.1; the comparison at each period's own lambda (1.2 and 2.2)
  is shown next to it.

| Measure | Lambda | Before 2008 | After 2008 | Difference | t |
| --- | --- | --- | --- | --- | --- |
| Probit coefficient | 1.1 in both | 9.784 (2.583) | -1.734 (11.076) | -11.518 (11.452) | -1.01 |
| Average marginal effect | 1.1 in both | 2.734 (0.720) | -0.432 (2.756) | -3.167 (2.871) | -1.10 |
| Ratio to the college coefficient | 1.1 in both | 14.610 (4.046) | -2.494 (15.702) | -17.103 (16.265) | -1.05 |
| Linear probability model | 1.1 in both | 2.641 (0.733) | -0.950 (2.932) | -3.591 (3.039) | -1.18 |
| Probit coefficient | 1.2 and 2.2 | 10.016 (2.593) | 8.610 (4.584) | -1.406 (5.249) | -0.27 |
| Average marginal effect | 1.2 and 2.2 | 2.799 (0.723) | 2.141 (1.139) | -0.658 (1.343) | -0.49 |
| Ratio to the college coefficient | 1.2 and 2.2 | 14.960 (4.070) | 12.184 (6.562) | -2.776 (7.580) | -0.37 |
| Linear probability model | 1.2 and 2.2 | 2.713 (0.738) | 2.151 (1.246) | -0.563 (1.438) | -0.39 |

Pooled model at lambda 1.1 (experienced return, its interaction with the post-2008 period, and an error
standard deviation of exp(omega) after 2008):

| Model | Experienced return | x post-2008 | omega | Log-likelihood, mean of five |
| --- | --- | --- | --- | --- |
| Probit | 9.356 (2.447) | -8.790 (7.564) | 0 (fixed) | -21,142.54 |
| Heteroskedastic probit | 8.997 (2.383) | -9.486 (7.093) | -0.142 (0.028) | -21,122.31 |

1. **The scale explanation is ruled out, and it would work the other way.** The estimated omega is -0.142
   (0.028): the error standard deviation after 2008 is exp(-0.142) = 0.87 of its pre-2008 value. Unobserved
   differences became smaller, not larger, so a probit would if anything overstate the post-2008
   coefficient relative to the pre-2008 one. Allowing for it moves the interaction from -8.79 to -9.49.
2. **The four measures agree.** Whatever the measure, the post-2008 change has a t statistic of -1.0 to
   -1.2 at the common lambda and -0.3 to -0.5 at each period's own lambda. Marginal effects, ratios and the
   linear probability model tell the same story as the probit coefficient, so the probit's functional form
   is not driving anything.
3. **The controls do not shrink together.** At the common lambda, the coefficient on a college degree is
   0.671 before 2008 and 0.706 after (ratio 1.05), high school 0.313 and 0.253 (0.81), some college 0.496
   and 0.417 (0.84), white 0.376 and 0.387 (1.03), eligibility 0.882 and 1.086 (1.23), defined-benefit
   coverage -0.191 and -0.276 (1.44). A pure change of scale would give one common ratio. This is the
   plan's remark about the thesis pension coefficient (1.55 to 1.91), on more coefficients.
4. **What the table also shows: on the corrected data the fall itself is not established.** At one common
   lambda the post-2008 coefficient is -1.7 with a standard error of 11.1 (at lambdas near 1 the experienced
   return hardly varies across ages in 2010-2019: Step 0.6, decision 58); at its own lambda it is 8.6 (4.6),
   close to the pre-2008 value. No version of the difference is near significance. This is decisions 57
   and 69 again, from another side, and it is Phase 2's question, not a scale problem.

For the text (Step 1.8): one paragraph, and this table in the appendix. The paragraph should say that a
change of scale cannot account for a weaker post-2008 coefficient, not that a fall has been confirmed.

## Step 1.4. Survey-design standard errors and the bootstrap (22 Nov 2026)

What changed: the standard errors. Until now every standard error was the robust (sandwich) variance of each
implicate combined with Rubin's rules, which treats households as independent draws with unequal weights. The
SCF is a dual-frame, stratified sample whose weights are calibrated, and the Fed provides 999 bootstrap
replicate weights that reproduce that design. From Step 1.4 on, the main standard errors follow the Fed's
recipe: the sampling variance is the variance of the 999 estimates on implicate 1, each with replicate weight
WT1Br x MMr, and the imputation variance (1 + 1/5) times the variance of the five full-sample estimates is
added. The bootstrap that redoes the lambda search in every draw (1,000 draws) gives percentile intervals
that include the uncertainty about lambda.

- The recipe. Replicate weight r = WT1Br x MMr, 0 where missing (the household was not drawn); it sums to the
  population in every replicate (2019: 1.286e8 households, to within 0.02%), WT1Br alone does not. Sampling
  variance on the first implicate only and the factor 1 + 1/5: the Fed's Standard Error Documentation. The
  variance formula (divisor R - 1, centred on the mean of the replicates) and the combination
  T = V_rep + (1 + 1/5) B: the open-source `scf_MIcombine` and its replicate design. The code of the Fed's
  SCFCOMBO could not be read from here, so this is the documented recipe, not a line-by-line copy.
- Code: `code/lib/replicate.py` (reading the files, the variance, the combination, the replicate fits in
  parallel), `code/02_analysis/17_replicate_se.py` (the 999 fits of 14 specs, `replicates`; the table) and
  `17_replicate_se.do` (the table in Stata, which also re-estimates the first `rep_check` = 3 replicates of
  every spec as its check of the Python loop); clustered standard errors (`cluster=` in `code/lib/probit.py`,
  `vce()` in `fit5`). Bootstrap: `code/02_analysis/18_bootstrap.py`, `18_bootstrap.do`, `run_bootstrap.bat`.
  `do run_all.do only <scripts>` (`run_stata_step14.bat`) runs named scripts on the data as built.
- Numbers: `output/tables/replicate_se.md`, `replicate_se.csv` (Stata), `replicate_se_python.csv`,
  `replicate_draws.csv` (the 13,986 replicate estimates).

### Standard errors of the main coefficients

| Outcome | Sample | Lambda | Coefficient | Model s.e. | Clustered s.e. | Replicate s.e. | Ratio | 95% interval (replicate) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Participation | Pooled | 1.1 | 7.735 | 1.758 | 1.968 | 1.610 | 0.92 | 4.57 to 10.90 |
| Participation | Before 2008 | 1.2 | 10.016 | 2.593 | 2.685 | 2.256 | 0.87 | 5.58 to 14.45 |
| Participation | After 2008 | 2.2 | 8.610 | 4.584 | 4.366 | 3.402 | 0.74 | 1.91 to 15.31 |
| Taxable | Pooled | 0.6 | 2.538 | 1.811 | 1.951 | 1.374 | 0.76 | -0.16 to 5.23 |
| Taxable | Before 2008 | 0.7 | 5.481 | 2.338 | 2.238 | 1.808 | 0.77 | 1.94 to 9.02 |
| Taxable | After 2008 | 2.0 | 10.962 | 5.914 | 5.384 | 4.087 | 0.69 | 2.95 to 18.97 |
| Retirement | Pooled | 1.5 | 6.165 | 1.628 | 1.717 | 1.303 | 0.80 | 3.57 to 8.76 |
| Retirement | Before 2008 | 1.5 | 7.298 | 2.656 | 2.802 | 2.019 | 0.76 | 3.30 to 11.30 |
| Retirement | After 2008 | 0.7 | -11.455 | 7.573 | 7.925 | 5.844 | 0.77 | -23.09 to 0.18 |
| Participation (common lambda) | Before 2008 | 1.1 | 9.784 | 2.583 | 2.594 | 2.288 | 0.89 | 5.28 to 14.29 |
| Participation (common lambda) | After 2008 | 1.1 | -1.734 | 11.076 | 14.555 | 8.089 | 0.73 | -17.74 to 14.27 |
| Risky share | Pooled | -0.6 | -0.216 | 0.101 |  | 0.079 | 0.79 | -0.38 to -0.05 |
| Share all | Pooled | 1.1 | 3.903 | 1.227 |  | 0.946 | 0.77 | 2.05 to 5.76 |
| Risk tolerance | Pooled | 1.7 | 2.560 | 1.132 |  | 0.896 | 0.79 | 0.80 to 4.32 |

1. **The replicate standard errors are smaller than the robust ones**, by a factor of 0.69 to
   0.92 (0.77 at the median). The likely reason is that the robust formula ignores the
   stratification of the SCF sample and the calibration of its weights, both of which make estimates more
   precise; this has not been tested here, and the plan expected the opposite sign. For pooled
   participation the replicate sampling standard error alone is 1.542.
2. **Clustering by wave x five-year cohort** (the thesis definition) changes the robust standard errors by a
   factor of 0.91 to 1.31: 1.12 for pooled participation (the
   thesis found 1.09), with 121 clusters pooled and
   44 after 2008, so the clustered numbers after 2008 rest on few
   clusters. Clustering is a robustness row; the replicate weights are the design.
3. **What the new standard errors change.** Participation: 7.735 (1.610) pooled,
   10.016 (2.256) before 2008, 8.610 (3.402) after 2008 at its own lambda. Risk tolerance:
   2.560 (0.896), 95% interval 0.80 to
   4.32. The post-2008 coefficient at the pooled lambda is still not
   informative: -1.734 (8.089). Nothing that was in doubt is settled by the smaller standard
   errors: after 2008 the coefficient goes with lambda (decision 69), and that is the bootstrap's question.
4. **Not yet redone with replicate weights:** the joint tests of Steps 1.1 and 1.2 (gains and losses, step
   function, weighting forms) still use the robust variances. Replicating them needs the replicate covariance
   of several coefficients; it is a small extension of the same loop.

### The bootstrap with the lambda search redone in every draw

1,000 draws; households drawn with replacement within each wave, the five implicates of a household together,
weights multiplied by the counts (decision 27); the same draws for the pooled, pre- and post-2008 samples; in
each draw and sample the participation probit at every lambda of the grid on every implicate and the Step 1.3
rule. Draw 1 is checked twice: the warm-started grid search gives the same coefficients as cold fits
(differences below 1e-9), and Stata re-estimates its 15 fits (rows `draw1_imp*` of `bootstrap.csv`). Run on
22 Nov from `run_bootstrap.bat` (12 processes, about two and a half hours); the draws are filed under the
specification (`data/derived/bootstrap/<tag>/`), so a change of specification starts a fresh set.
Numbers: `output/tables/bootstrap.md`, `bootstrap.csv` (Stata), `bootstrap_python.csv`, `bootstrap_draws.csv`.

| Sample | Replicate s.e. | Bootstrap s.d., fixed lambda | 95% interval, fixed lambda | 95% interval, lambda searched | Lambda chosen: median (95% range) | Share of draws with lambda < 0 |
| --- | --- | --- | --- | --- | --- | --- |
| Pooled | 1.610 | 1.608 | 4.74 to 11.07 | 4.68 to 11.42 | 1.1 (0.7 to 1.5) | 0.01 |
| Before 2008 | 2.256 | 2.389 | 5.34 to 14.91 | 5.52 to 14.97 | 1.2 (0.7 to 1.7) | 0.00 |
| After 2008 | 3.402 | 4.217 | 0.21 to 17.10 | -24.58 to 19.77 | 1.8 (-1.0 to 3.0) | 0.17 |

| After minus before 2008 | s.d. | 95% interval | Share of draws below 0 |
| --- | --- | --- | --- |
| At one common lambda | 10.488 | -30.52 to 10.62 | 0.86 |
| Each period at the lambda it chooses in the draw | 13.115 | -35.72 to 10.32 | 0.67 |

1. **Pooled and before 2008 the search costs little.** Searching lambda in every draw widens the interval
   only slightly (4.74 to 11.07 at the fixed lambda,
   4.68 to 11.42 with the search, pooled), and the
   lambda chosen stays between 0.7 and 1.5 pooled and
   between 0.7 and 1.7 before 2008. The bootstrap spread at
   the fixed lambda is 1.608 pooled, 2.389 before 2008 and
   4.217 after, against replicate standard errors of 1.610,
   2.256 and 3.402: the same pooled, and
   larger in the two subsamples. The two are different designs (households drawn within waves here; the Fed's
   strata and calibrated weights there), and the replicate figure also carries the imputation variance.
2. **After 2008 the uncertainty about lambda dominates everything.** At the fixed lambda of the full sample the
   interval is 0.21 to 17.10; with the search it is
   -24.58 to 19.77. The lambda chosen ranges from
   -1.0 to 2.95; 17%
   of the draws choose a negative lambda and 9.1% an edge of the grid (pooled:
   0.6%). The draws fall into three groups, lambda below 0 (170 draws),
   0.1 to 1.0 (261) and above 1.0 (569): the three peaks of the full-sample likelihood
   (decision 69), now as a sampling distribution. The fixed-lambda standard error after 2008, replicate or
   bootstrap, is therefore conditional on a lambda the data do not determine and understates the uncertainty.
3. **The change after 2008.** After minus before 2008, at one common lambda: 95% interval
   -30.52 to 10.62, with
   85.7% of the draws below zero; with each period at the
   lambda it chooses in the draw, -35.72 to
   10.32 and 67.4%.
   Zero is well inside both intervals: the draws lean towards a fall, and do not establish one.
4. **Against the thesis bootstrap** (200 draws on the thesis data, grid from 0; only its results file exists,
   decision 10). There 34% of the post-2008 draws chose lambda = 0, the lower edge of that
   grid; here no draw chooses 0 and 17% go below it, 8.0%
   to the new edge at -1. So the pile-up at 0 in the thesis was the grid's edge, as the plan suspected, and the
   wider grid moves part of it rather than removing it. The two bootstraps differ in data, controls and
   timing, so only this pattern is compared.

### What depends on the mentor's answers

- **Bootstrap design (B8).** Households resampled within wave for the lambda-search bootstrap; replicate
  weights for the main standard errors, as proposed.
- **Power simulation (Step 1.9).** The plan scales simulated noise by r = (variance of the pooled coefficient
  from Step 1.4) / (robust variance from one fit), expecting r > 1. With the replicate standard errors r is
  below 1 for pooled participation, so the correction would not add noise. Which variance r should use is a
  question for the mentor.
- Any change of specification (pension control, lambda rule, grid, timing) means rerunning the replicate loop
  (about 15 minutes) and the bootstrap (about two and a half hours on 12 processes).
