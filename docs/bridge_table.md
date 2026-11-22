# Bridge table: from the thesis numbers to the corrected specification

Decision 37. Every fix found in the audit (`docs/thesis_audit_2026-11-19.md`) is applied on its own, in a
fixed order, and each row shows what that one change does to the thesis regressions. The regressions, the
lambdas and the inference are those of the thesis throughout (five implicates, Rubin's rules, robust standard
errors), so nothing but the listed change moves a number. Steps 1.1 to 1.7 of the plan change the
specification and the inference afterwards.

- Numbers: `output/tables/bridge_table.md` (the table), `bridge_table.csv` (every number), `bridge_lambda.csv`.
  They are written by code; this file only comments on them.
- To reproduce: double-click `run_stata_bridge.bat` (Stata, 16 minutes on 22 Nov 2026; log
  `output/logs/run_bridge.log`), then `python code/02_analysis/03_bridge_table.py lambda <steps>` and
  `python code/02_analysis/03_bridge_table.py table`.
- Each step is a profile in `config/config.do` (`profile_<step>`), built into `data/derived/profiles/<step>/`.
  A test checks that each profile differs from the one before it in exactly one switch.
- The switch behind each step was turned on in `config/config.do` in its own commit, in the order below.

## Step 0. The thesis, rebuilt (22 Nov 2026)

Under the thesis settings the rebuilt pipeline gives every number of thesis Tables 2, 3, 7 and 8 that the
bridge follows, to three decimals: participation 7.991 (1.689), 8.985 (2.199), 3.410 (2.538); risky share
-0.171 (0.220); risk tolerance -1.328 (1.031); taxable 3.283, 5.218, 3.808; retirement 6.288, 7.357, 1.412.
Table 1's participation rates and mean income also match (0.541, 0.245, 0.499; $149,099). Stata and the
Python probit agree to 5e-7 on every participation coefficient of every step.

The rule for lambda matters before any fix. On implicate 1 (the thesis rule) the best lambdas are 1.0, 1.2
and 0.0, as in the thesis. On the log-likelihood summed over five implicates (Step 1.3's rule) they are 1.2,
1.3 and 2.6: after 2008 the surface has two peaks, 0.01 log points apart on implicate 1 and 4.2 apart on
the sum.

## Step 1. Education from EDCL

Switch: `educ_coding = corrected`. The three dummies become high school, some college and degree (EDCL 2, 3, 4)
instead of bachelor's, master's and doctorate (EDUC 12, 13, 14).

| | Pooled | Pre-2008 | Post-2008 |
| --- | --- | --- | --- |
| Before | 7.991 (1.689) | 8.985 (2.199) | 3.410 (2.538) |
| After | 8.534 (1.691) | 9.683 (2.209) | 3.732 (2.549) |

Every experience coefficient rises a little and the pattern is unchanged; these are the numbers the audit
previewed. Taxable and retirement coefficients rise by 0.4 to 0.7; risk tolerance goes from -1.328 to -1.451
(still on the question as asked); risky share does not move. On implicate 1 the pooled lambda becomes 0.9.

## Step 2. Single deflation

Switch: `deflation = single`. The extract amounts are used as they are (constant dollars of the extract's
vintage) instead of being multiplied again by CPI(2019)/CPI(wave).

| | Pooled | Pre-2008 | Post-2008 |
| --- | --- | --- | --- |
| Before | 8.534 (1.691) | 9.683 (2.209) | 3.732 (2.549) |
| After | 8.373 (1.687) | 9.480 (2.209) | 3.724 (2.548) |

A small fall before 2008 and pooled, nothing after 2008: the second deflation distorted the two income terms
most in the early waves, where the factor was largest. Mean income in the sample falls from $149,099 to
$111,119 (2022 dollars), so thesis Table 1's dollar figures were about a third too high on average. Risky share
moves from -0.170 to -0.125; taxable pooled from 3.735 to 3.373. The sample and all participation rates are
unchanged. In this row taxable and retirement equity are still built the thesis way (X3822 from the full
file, retirement equity as a residual); step 4 replaces that.

## Step 3. Risk-tolerance scale

Switch: `risk_scale = corrected`. The ordered probit uses 5 - X3014, so that higher means more tolerant, as
the thesis text describes.

| | Risk tolerance (ordered probit, lambda 1.5) |
| --- | --- |
| Before | -1.448 (1.032) |
| After | 1.448 (1.032) |

The sign flips and nothing else changes, which confirms the audit's reading (problem 2): the thesis regression
ran on the question as asked, where 1 is the most tolerant answer. The coefficient now has the sign Malmendier
and Nagel report and is not significant. No other regression uses this variable.

## Step 4. Retirement equity from RETEQ

Switch: `retirement_equity = reteq`. Retirement equity is the Fed's RETEQ and taxable equity is STOCKS + STMUTF,
instead of X3822 from the full file and a residual of total equity.

| | Retirement, pooled | Retirement, pre-2008 | Retirement, post-2008 |
| --- | --- | --- | --- |
| Before | 6.738 (1.735) | 7.921 (2.340) | 1.928 (4.610) |
| After | 6.665 (1.752) | 8.035 (2.397) | -0.178 (4.719) |

The share of households counted as retirement participants falls from 49.9% to 45.7%. Before the fix, 16.9% of
"retirement participants" in 1989, 7.0% in 2007 and 5.6% in 2019 held no retirement equity by the Fed's
measure. Total participation and taxable participation are untouched: the same households hold stock funds
by either measure, so the taxable coefficients do not move at all. Risky share (-0.125 to -0.126) and risk
tolerance (1.448 to 1.372) move slightly because the share of liquid assets in retirement accounts is a
control in those two regressions.

## Step 5. Return timing (calendar)

Switch: `return_timing = calendar`. A household surveyed in year t has a history that ends with calendar
year t-1; in the thesis it ended a year earlier (for the 2010 wave, with 2008 and without the 2009 rebound).
Decision 36: calendar timing is the main specification, **to be confirmed with the mentor**. The row above
(step 4) is the same specification under the thesis timing and stays in the table either way.

At the thesis lambdas:

| | Pooled, lambda 1.0 | Pre-2008, lambda 1.2 | Post-2008, lambda 0.0 |
| --- | --- | --- | --- |
| Before | 8.373 (1.687) | 9.480 (2.209) | 3.724 (2.548) |
| After | 7.601 (1.904) | 9.239 (2.688) | 2.140 (2.867) |

At the lambda each sample chooses (five implicates summed):

| | Pooled | Pre-2008 | Post-2008 |
| --- | --- | --- | --- |
| Before | 8.209 (1.637) at 1.1 | 9.467 (2.191) at 1.3 | 3.197 (1.821) at 2.6 |
| After | 7.687 (1.927) at 0.9 | 9.172 (2.671) at 1.1 | 7.866 (4.306) at 2.5 |

This is the fix that matters. Three things change:

1. Standard errors rise in every sample (pre-2008 by about a fifth, pooled by about an eighth). The coefficients
   before 2008 and pooled fall a little and stay clearly positive.
2. After 2008 the two rules for lambda now agree on 2.5, and the lambda = 0 peak is 9.7 log points lower on the
   five-implicate sum (it was 4.2 lower under the thesis timing). At lambda 2.5 the post-2008 coefficient is
   7.866 with a standard error of 4.306: about the size of the pre-2008 coefficient, and too imprecise to tell
   from either zero or the pre-2008 value. At lambda 0 it is 2.140 (2.867). So whether the effect
   "weakened after 2008" now depends on which lambda is used after 2008. That is the question Phase 2 is
   designed to answer (strength against shape); the bridge does not answer it.
3. The account split at one common lambda of 1.0 stops being informative after 2008: taxable -3.213 (10.767),
   retirement -13.633 (12.061), with standard errors more than twice as large as under the thesis timing. Under calendar
   timing the experienced return at middle values of lambda hardly differs across ages in 2010-2019
   (`docs/phase0_checks.md`, Step 0.6: a standard deviation of 0.12 points at lambda 1.2, against 0.33 under
   the thesis timing). Thesis Table 8 cannot be carried over with lambda fixed at 1.0.

Risk tolerance: 1.372 (1.032) to 1.582 (1.192).

## Step 6. 2025-dollar extracts

Switch: `extract_vintage = extract_2025usd` (step (c) of decision 6). The Fed now serves every extract in 2025
dollars: the same households, every dollar amount multiplied by 1.0944.

| | Pooled, lambda 1.0 | Pre-2008, lambda 1.2 | Post-2008, lambda 0.0 |
| --- | --- | --- | --- |
| Before | 7.601 (1.904) | 9.239 (2.688) | 2.140 (2.867) |
| After | 7.601 (1.904) | 9.239 (2.688) | 2.140 (2.867) |

**The 1989-2019 results do not move.** The largest change in any of the eleven coefficients is 0.003 (taxable,
post-2008, whose standard error is 10.8); the three participation coefficients change by at most 0.0003 and no
chosen lambda changes. The only trace is the +1 inside ln(x + 1). Mean income is $121,606 in 2025 dollars
($111,119 x 1.0944). From here on the pipeline reads `data/raw/scf/extract_2025usd/`; the 2022-dollar files
are needed only by the thesis profile (Gate 0).
