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

## Step 0.3 Fast probit and computing budget (21 Nov)

Library: `code/lib/probit.py` (weighted Newton probit, warm starts), `lambda_grid.py` (profile likelihood
along the grid), `bootstrap.py` (household bootstrap by weights), `experience.py`, `rubin.py`,
`analysis_data.py`. Timing: `code/00_audit/step0_3_timing.py`, log `output/logs/step0_3_timing.log`,
table `output/tables/computing_budget.csv`. Tests: `python -m pytest tests` (20 tests at this step; 33 with Step 0.8).

Checks against known answers:

- On the rebuilt data the library reproduces Stata's `probit [pw=wgt], vce(robust)` for all three Gate 0
  cases: implicate-1 coefficient within 1e-6, log-likelihood to every printed digit, Rubin coefficient and
  standard error within 1e-5. It matches statsmodels' weighted probit on simulated data within 1e-7.
- Cold and warm starts give the same log-likelihood at lambda 0, 1, 1.2, 2.5 and 5: largest difference
  7e-12 (weights mean one).
- A bootstrap draw by weights gives the same coefficients (1e-8) and log-likelihood as the same draw by
  copied rows. Draws depend only on base seed + draw number: 1 or 2 processes, any order, same draws.
- Simulated data with beta 8 and lambda 1.2: the grid search puts the truth inside the 95% set.
- `reproduce_thesis_core.py` now calls the library and prints the 19 Nov log line for line.

Timings, single-threaded, so seconds are core-seconds (2-core Linux machine, numpy 2.2):

| Fit | N (implicate 1) | Newton steps | Seconds per fit |
| --- | --- | --- | --- |
| Stata SE, cold, robust errors | 44,473 | | 1.4 |
| Python, cold | 44,473 | 6 | 0.130 |
| Python, warm along the grid, pooled | 44,473 | 3.0 | 0.085 |
| Python, warm, pre-2008 / post-2008 | 23,686 / 20,787 | 3.0 | 0.035 / 0.027 |
| Bootstrap draw, warm, pooled (zero-count households dropped) | about 28,000 | 3.0 | 0.059 |
| Bootstrap draw, pre / post / 4-wave block / 3-wave window | | 3.0 | 0.027 / 0.019 / 0.012 / 0.014 |

One full bootstrap draw (5 implicates x 51 lambdas, pooled) takes 15 seconds. Starting every lambda of a
draw from the full-sample fit at that lambda is slower (4.0 steps) than warm-starting along the grid (3.0),
so draws warm-start along the grid. Two processes run 1.99 times as fast as one.

Budget, fits as in the plan's Step 0.3 table (61-point grid, 5 implicates), at the speeds above:

| Job | Step | Fits | Seconds per fit | Core-hours | Hours on 2 cores |
| --- | --- | --- | --- | --- | --- |
| Bootstrap with lambda search, pooled | 1.4 | 305,000 | 0.059 | 5.0 | 2.5 |
| Same draws, before and after 2008 | 1.4 | 610,000 | 0.023 | 3.9 | 1.9 |
| Replicate-weight SEs, per specification | 1.4 | 1,000 | 0.059 | 0.02 | 0.01 |
| Power simulation | 1.9 | 8,000 | 0.085 | 0.2 | 0.1 |
| Shape test against noise | 2.3 | 61,000 | 0.031 | 0.5 | 0.3 |
| Same-length blocks | 2.4 | 610,000 | 0.012 | 2.0 | 1.0 |
| Cuts everywhere | 2.5 | 146,400 | 0.031 | 1.3 | 0.6 |
| Rolling windows with bands | 3.4 | 1,372,500 | 0.014 | 5.2 | 2.6 |
| Phase 4 rerun of 2.3 to 3.4 with 13 waves (x 13/11) | 4 | | | 10.6 | 5.3 |
| Total | | 3,113,900 | | 28.5 | 14.3 |

Reading, by the plan's decision rule: the whole list fits into one or two nights on two cores, so no trim is
needed and the plan's settings stand (1,000 draws, full grid, five implicates). Caveats: the times are for
the thesis specification (97 regressors). Period-specific age profiles (Step 2.1) add about 50 age dummies;
the cost of a fit grows roughly with the square of the number of regressors, so Phase 2 jobs may take about
twice as long, which still fits. Stata stays out of the loops: at 1.4 seconds a fit the list would take
about 1,200 hours.

## Step 0.4 Weight scale (answered 19 Nov; confirmed 21 Nov)

The thesis LR of 162.01 is unweighted, on implicate 1, with the pooled model at lambda 0.6. Table 10 is on
population-scale weights (mean weight 4,323). See the audit, problem 5.

Confirmed on 21 Nov from the Stata-built data: `run_all.do` reproduces the Table 10 log-likelihoods
(population scale) in Stata, and `code/00_audit/step0_4_lr_check.py` recomputes the LR with the probit that
matches Stata's: 162.01 without weights at pooled lambda 0.6 (157.09 at 1.0); with population weights the
statistic is 736,922 at 0.6 and 698,240 at 1.0, or 161.53 at 1.0 after dividing by the mean weight.
Log: `output/logs/step0_4_lr_check.log`.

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

## Step 0.7 SCF codebook (21 Nov)

Full table and sources: `docs/scf_codebook_check.md`. 2022 and 2025 from the codebooks only.

| Item | Exists | Consistent? |
| --- | --- | --- |
| Replicate weights | every wave (X42001 files) | yes; files still to download |
| Plan eligibility, separate from participation | X4135-X4138 and spouse X4735-X4738, 1989-2025; X11260 from 2004 | yes; eligibility is for "any such plan", DB or account plan |
| Job tenure with the current employer | X4115 / X4715, 1989-2025 (top-coded at 50) | yes |
| Automatic enrolment | no question in any wave | Plan B: eligibility x hired after 2006 |
| Internet for saving and investment decisions | code 5 in X7112-X7121, X6865-X6868; extract IINTERNET from 1998 | yes, 1998-2025 |
| Broader internet measure | institution dealt with online, 1995-2013; online banking (X7593), 2016-2025; computer to manage money (X6497), 2001-2013 | no: the extract's INTERNET switches definition at 2016 |
| Whitelist demographics, 2022 and 2025 | AGE, EDUC/EDCL, RACE, MARRIED, KIDS | yes, except RACE: from 2022 the spouse's answers replace the respondent's when X8000 = 1, and from 2025 Middle-Eastern counts as white |

## Step 0.8 2022 and 2025: whitelist built, everything else sealed (21 Nov)

`code/01_build/04_holdout_waves.do`, run by `run_all.do`, reads only the whitelist
(`yy1 y1 wgt age educ edcl race married kids`, set in `config/config.do`) from
`data/raw/scf/extract_2025usd/rscfp2022.dta` and `rscfp2025.dta` and writes `data/derived/holdout_open.dta`:
all heads aged 25 to 75, with the controls built from those variables (white, married, kids squared, both
education codings). 4,038 households in 2022 and 3,826 in 2025, five implicates each. No sample rule is
applied, because the positive-liquid-asset rule needs a sealed variable.

The sealed part (every other variable the pipeline uses, X3014 and X3822 from the full files, and the sample
flag) is the program `holdout_sealed_part`. It runs only when `holdout_open` is 1, so until Phase 4 no
sealed 2022 or 2025 variable is read by anyone, and `data/sealed/` stays empty. This is stricter than
writing the sealed file now and locking it, and it is what the plan's Phase 4 describes ("it builds the
sealed covariates"). The code path is tested now: the seal test runs it on 2019, an open wave, and its sample
flag reproduces the 2019 household count of the main build.

The seal, both languages:

| Where | Guard | Test |
| --- | --- | --- |
| Stata | `use_sealed` and `holdout_check_waves` (`code/lib/holdout.do`) stop with error 459 while the flag is off | `tests/stata/test_seal.do`, run at the end of `run_all.do`: PASS |
| Python | `load_sealed()` and `load_holdout_open()` (`code/lib/holdout.py`) raise `SealedError`; a non-whitelisted column is refused before any file is opened. Python never reads the raw 2022/2025 files | `tests/test_seal.py`: also checks that `holdout_open` is 0, that the open file holds only whitelisted names, and that no other script names the raw 2022/2025 files or `data/sealed/` |

`mechanical_lambda_check.py` now takes 2022 and 2025 ages and weights from `holdout_open.dta`; its Step 0.6
log is reproduced line for line.

Experienced returns: `data/derived/experience_lookup.dta` now covers all 13 waves (51 lambdas, ages 25-75).
The Python and Stata versions agree to 1e-12 in every wave. The return series runs to the row labelled 2025
(January 2024 to January 2025), which is what calendar timing needs for the 2025 wave.

| Wave | Most recent return, thesis timing | Most recent return, calendar timing |
| --- | --- | --- |
| 2022 | +16.2% (January 2020 to January 2021) | +13.7% (2021) |
| 2025 | +19.8% (January 2023 to January 2024) | +22.2% (2024) |

Two facts for the paper: the COVID crash does not appear as a negative year in January-to-January annual
returns (January 2020 to January 2021 is +16.2%); the 2022 fall (-17.3%, January 2022 to January 2023) is in
the history of the 2025 wave only, under either timing.

After the change, `run_all.do` still gives 7.991 (1.689), 8.985 (2.199) and 3.410 (2.538) under the thesis
settings; `output/tables/gate0_comparison.csv` is unchanged to every digit. Whole run: 54 seconds.

Not done here: the 2022 and 2025 replicate-weight files (with the rest, Step 1.4). Labour-force status,
self-employment, DB coverage and risk tolerance are controls but are not on the whitelist, so they stay sealed;
the plan's 2019 stand-ins (Step 1.9) do not need them.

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

## Gate 0 (21 Nov): met

| Condition (plan, Gate 0) | Result | Evidence |
| --- | --- | --- |
| Rebuilt code reproduces thesis Tables 2 and 3 to three decimals | Yes: 7.991 (1.689), 8.985 (2.199), 3.410 (2.538), with the thesis N and log-likelihoods, from raw data in Stata; still true after Steps 0.3-0.8 | `output/logs/run_all.log` (21 Nov, 14:26), `output/tables/gate0_comparison.csv` |
| The weight scale of each statistic is known | Yes: the LR is unweighted, Table 10 is on population weights; confirmed on the Stata-built data | Step 0.4 above |
| The budget shows the planned jobs are feasible | Yes: about 28 core-hours in all, no trims | Step 0.3 above |

All Phase 0 steps are done: 0.1 literature (first pass), 0.2 pipeline, 0.3 budget, 0.4 weights, 0.5 tests on
implicate 1, 0.6 lambda check, 0.7 codebook, 0.8 holdout. Checks in force: `run_all.do` ends with the Gate 0
comparison and the Stata seal test; `python -m pytest tests` runs 33 known-truth and seal tests.

Outside the gate and still open: the replicate-weight files (needed in Step 1.4), the Google Scholar pass of the
literature check, and the talk with the mentor about the education coding, the risk-tolerance sign and the
return timing before Phase 1 changes those switches.
