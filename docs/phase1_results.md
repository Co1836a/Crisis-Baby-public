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
