# Phase 0 checks

Results of the Phase 0 steps that are checks, not code. Scripts are in `code/00_audit/`, logs in `output/logs/`.

## Step 0.2 Rebuilt pipeline and Gate 0 (21 Nov)

`do run_all.do`, thesis settings, StataNow 19.5 SE, 29 seconds from raw files to the comparison.

| Sample | Lambda | Rebuilt beta (se) | Thesis | N, implicate 1 | Log-likelihood, implicate 1 |
| --- | --- | --- | --- | --- | --- |
| Pooled | 1.0 | 7.991 (1.689) | 7.991 (1.689) | 44,473 | -78,378,424 |
| Pre-2008 | 1.2 | 8.985 (2.199) | 8.985 (2.199) | 23,686 | -48,335,999 |
| Post-2008 | 0.0 | 3.410 (2.538) | 3.410 (2.538) | 20,787 | -29,693,305 |

The rebuilt analysis file has the same 222,368 household-implicate rows as the thesis file. Every variable
compared agrees to float rounding (the thesis file is stored in single precision); the education dummies
agree under the corrected coding, and the thesis coding is what reproduces the tables. Three independent
routes now give the same numbers: the thesis logs, the Python probit on the thesis data, and Stata from raw data.

Not rebuilt yet: thesis Tables 1 and 4 to 10 and the figures. Table 11 cannot be reproduced exactly (decision 10).

## Step 0.3 Timing so far (21 Nov)

Stata SE uses one core: 1.4 seconds per weighted probit with robust errors (97 regressors, 44,473
households). The hand-written Python probit takes 0.18 seconds from a cold start on a two-core machine.
Still to do: warm starts along the lambda grid, the weight-based bootstrap, and the budget table.

## Step 0.4 Weight scale (answered 19 Nov; Stata confirmation pending)

The thesis LR of 162.01 is unweighted, on implicate 1, with the pooled model at lambda 0.6. Table 10 is on
population-scale weights (mean weight 4,323). See the audit, problem 5.

## Step 0.5 Tests on implicate 1 (answered 19 Nov)

Table 6 and Table 9 tests were run on implicate 1 only. See the audit, problem 6.

## Step 0.6 Mechanical check on lambda (20 Nov)

Correlation between demeaned experienced returns at different lambda, and their standard deviation in
percentage points, household-weighted, thesis timing. `mechanical_lambda_check.py`.

| Block | corr(0, 2.5) | corr(0, 1.2) | corr(1.2, 2.5) | sd at 0 | sd at 1.2 | sd at 2.5 |
| --- | --- | --- | --- | --- | --- | --- |
| Pre-2008, 7 waves | -0.25 | 0.25 | 0.65 | 0.87 | 0.59 | 0.75 |
| Post-2008, 4 waves | 0.28 | 0.35 | 0.95 | 0.52 | 0.33 | 0.73 |
| Post-2008, 6 waves (to 2025) | 0.13 | 0.17 | 0.92 | 0.67 | 0.33 | 0.71 |
| Four-wave blocks, range over 10 blocks | -0.30 to 0.50 | -0.20 to 0.61 | 0.68 to 0.97 | 0.48 to 0.69 | 0.12 to 0.71 | 0.19 to 1.13 |

Reading, by the plan's decision rule:

1. The correlation between lambda 0 and lambda 2.5 is low in every block. The two values give clearly
   different regressors, before and after 2008. So the two-peaked post-2008 likelihood is not a case of two
   lambdas that the data cannot tell apart by construction, and lambda is not mechanically unidentified.
2. The correlation is not much lower after 2008 than before, so a wrong lambda does not cost more after 2008.
3. What does differ is the amount of identifying variation at middle values of lambda. At lambda 1.2 the
   demeaned experienced return has a standard deviation of 0.59 points before 2008 and 0.33 after; in
   2016-2025 it is 0.12. With the same sample size, the standard error of beta at lambda 1.2 is therefore
   about 1.8 times larger after 2008. At lambda 0 and 2.5 there is as much variation after 2008 as before.
4. Lambda values from about 1.2 to 2.5 are highly correlated with each other after 2008 (0.95) and nearly
   unrelated to lambda 0. A weak signal spread over two distinct directions, one of them reached at the lower
   grid bound, is a setting in which a bootstrap would be expected to split between two modes. This is a
   conjecture for Step 2.3 to test, not a result.
5. Adding 2022 and 2025 does not add identifying variation at lambda 1.2 (0.33 with four waves or six).

Under calendar timing (see the audit, problem 12) the pattern is the same and stronger: sd at lambda 1.2 is
0.50 before 2008, 0.12 in 2010-2019 and 0.28 in 2010-2025.

For Phase 2: fixing lambda is not justified by collinearity. It may still be justified by low signal, which
is what the simulation in Step 2.3 measures.

## Data vintage check (20 Nov)

2025-dollar extracts against the 2022-dollar extracts used in the thesis, 1989-2019, all 11 waves:

- same households and identifiers in every wave;
- every dollar variable checked is multiplied by exactly 1.0944 in every wave, income included;
- weights, age, education and the other non-dollar variables checked are identical;
- five variables are new (`mpdebt`, `mpsave`, `mpspend`, `totspendnh`, `vacation`);
- in the 1989 file the identifiers are named `x1` and `xx1`, not `y1` and `yy1`.

A uniform factor shifts every log amount by a constant, which the constant and the income terms absorb. So
results for 1989-2019 should not depend on the vintage, apart from the `+1` inside `ln(x + 1)`.

2022 and 2025: only variable names were read. Both extracts have the same 362 variable names as 2019,
including the whitelist and the internet variables. The replicate-weight files have not been downloaded.
