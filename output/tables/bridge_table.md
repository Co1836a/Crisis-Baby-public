<!-- Written by code/02_analysis/03_bridge_table.py. Do not edit by hand. -->

**Steps.** Each row changes one thing in the row above it and keeps everything else.

| Step | Change |
| --- | --- |
| 0 thesis | Thesis settings, rebuilt from raw data |
| 1 educ | Education from EDCL (was EDUC = 12, 13, 14) |
| 2 deflation | Extract dollars used as they are (were deflated a second time) |
| 3 risk | Risk tolerance reversed, so that higher = more tolerant |
| 4 reteq | Retirement equity from RETEQ, taxable from STOCKS + STMUTF (was a residual) |
| 5 timing | Return histories end with the calendar year before the survey (ended a year earlier) |
| 6 vintage | 2025-dollar extracts (were 2022-dollar) |

**A. Participation probit: coefficient on the experienced return (standard error), at the thesis lambdas.**

| Step | Pooled, lambda 1.0 | Pre-2008, lambda 1.2 | Post-2008, lambda 0.0 |
| --- | --- | --- | --- |
| Thesis, as printed | 7.991 (1.689) | 8.985 (2.199) | 3.410 (2.538) |
| 0 thesis | 7.991 (1.689) | 8.985 (2.199) | 3.410 (2.538) |
| 1 educ | 8.534 (1.691) | 9.683 (2.209) | 3.732 (2.549) |
| 2 deflation | 8.373 (1.687) | 9.480 (2.209) | 3.724 (2.548) |
| 3 risk | 8.373 (1.687) | 9.480 (2.209) | 3.724 (2.548) |
| 4 reteq | 8.373 (1.687) | 9.480 (2.209) | 3.724 (2.548) |
| 5 timing | 7.601 (1.904) | 9.239 (2.688) | 2.140 (2.867) |
| 6 vintage | 7.601 (1.904) | 9.239 (2.688) | 2.140 (2.867) |

**B. Participation probit: the lambda each step would choose, and the coefficient there.** First number: best lambda on implicate 1 (the thesis rule). Second: best lambda on the log-likelihood summed over five implicates (the Step 1.3 rule), with the coefficient at that lambda. Grid -1 to 5; a star marks a lambda at the edge of the grid.

| Step | Pooled: lambda | Pooled: coefficient | Pre-2008: lambda | Pre-2008: coefficient | Post-2008: lambda | Post-2008: coefficient |
| --- | --- | --- | --- | --- | --- | --- |
| 0 thesis | 1.0 / 1.2 | 7.741 (1.588) | 1.2 / 1.3 | 9.017 (2.180) | -0.2 / 2.6 | 3.030 (1.819) |
| 1 educ | 0.9 / 1.0 | 8.534 (1.691) | 1.2 / 1.3 | 9.672 (2.190) | -0.2 / 2.6 | 3.199 (1.822) |
| 2 deflation | 0.9 / 1.1 | 8.209 (1.637) | 1.2 / 1.3 | 9.467 (2.191) | -0.2 / 2.6 | 3.197 (1.821) |
| 3 risk | 0.9 / 1.1 | 8.209 (1.637) | 1.2 / 1.3 | 9.467 (2.191) | -0.2 / 2.6 | 3.197 (1.821) |
| 4 reteq | 0.9 / 1.1 | 8.209 (1.637) | 1.2 / 1.3 | 9.467 (2.191) | -0.2 / 2.6 | 3.197 (1.821) |
| 5 timing | 0.8 / 0.9 | 7.687 (1.927) | 1.0 / 1.1 | 9.172 (2.671) | 2.5 / 2.5 | 7.866 (4.306) |
| 6 vintage | 0.8 / 0.9 | 7.687 (1.927) | 1.0 / 1.1 | 9.172 (2.671) | 2.5 / 2.5 | 7.867 (4.305) |

**C. Other thesis regressions.** Risky share among participants (OLS, lambda 0.0); risk tolerance (ordered probit, lambda 1.5); taxable and retirement participation (probit, lambda 1.0).

| Step | Risky share | Risk tolerance | Taxable, pooled | Taxable, pre | Taxable, post | Retirement, pooled | Retirement, pre | Retirement, post |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Thesis, as printed | -0.171 (0.220) | -1.328 (1.031) | 3.283 (1.684) | 5.218 (2.174) | 3.808 (4.783) | 6.288 (1.738) | 7.357 (2.329) | 1.412 (4.586) |
| 0 thesis | -0.171 (0.220) | -1.328 (1.031) | 3.283 (1.684) | 5.218 (2.174) | 3.808 (4.783) | 6.288 (1.738) | 7.357 (2.329) | 1.412 (4.586) |
| 1 educ | -0.170 (0.220) | -1.451 (1.033) | 3.735 (1.694) | 5.870 (2.190) | 4.405 (4.795) | 6.691 (1.739) | 7.938 (2.339) | 1.870 (4.610) |
| 2 deflation | -0.125 (0.219) | -1.448 (1.032) | 3.373 (1.691) | 5.677 (2.186) | 4.219 (4.793) | 6.738 (1.735) | 7.921 (2.340) | 1.928 (4.610) |
| 3 risk | -0.125 (0.219) | 1.448 (1.032) | 3.373 (1.691) | 5.677 (2.186) | 4.219 (4.793) | 6.738 (1.735) | 7.921 (2.340) | 1.928 (4.610) |
| 4 reteq | -0.126 (0.224) | 1.372 (1.032) | 3.373 (1.691) | 5.677 (2.186) | 4.219 (4.793) | 6.665 (1.752) | 8.035 (2.397) | -0.178 (4.719) |
| 5 timing | -0.126 (0.232) | 1.582 (1.192) | 2.024 (1.876) | 5.307 (2.540) | -3.213 (10.767) | 5.446 (2.007) | 6.256 (2.875) | -13.633 (12.061) |
| 6 vintage | -0.126 (0.232) | 1.581 (1.192) | 2.024 (1.876) | 5.307 (2.540) | -3.210 (10.767) | 5.445 (2.007) | 6.256 (2.875) | -13.631 (12.061) |

**D. Descriptive rows** (implicate 1, weighted). The last columns give the share of "retirement participants" who hold no retirement equity by the Fed's RETEQ.

| Step | Holds stocks | Taxable | Retirement | Mean income ($) | No RETEQ, 1989 | No RETEQ, 2007 | No RETEQ, 2019 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Thesis, as printed (Table 1) | 0.541 | 0.245 | 0.499 | 149,099 |  |  |  |
| 0 thesis | 0.541 | 0.245 | 0.499 | 149,099 | 16.9% | 7.0% | 5.6% |
| 1 educ | 0.541 | 0.245 | 0.499 | 149,099 | 16.9% | 7.0% | 5.6% |
| 2 deflation | 0.541 | 0.245 | 0.499 | 111,119 | 16.9% | 7.0% | 5.6% |
| 3 risk | 0.541 | 0.245 | 0.499 | 111,119 | 16.9% | 7.0% | 5.6% |
| 4 reteq | 0.541 | 0.245 | 0.457 | 111,119 | 0.0% | 0.0% | 0.0% |
| 5 timing | 0.541 | 0.245 | 0.457 | 111,119 | 0.0% | 0.0% | 0.0% |
| 6 vintage | 0.541 | 0.245 | 0.457 | 121,606 | 0.0% | 0.0% | 0.0% |
