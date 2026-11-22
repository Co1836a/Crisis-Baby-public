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
