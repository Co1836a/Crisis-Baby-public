# Thesis audit, 19 November 2026

What produced the thesis numbers, whether they can be reproduced, and what is wrong with them.
Evidence: file modification times, script contents and logs in `archive/thesis_2026-05/`, and
`code/00_audit/reproduce_thesis_core.py` (output in `output/logs/gate0_preview_2026-11-19.log`).
No Stata was run; items marked "confirm" need a Stata re-run in Step 0.2.

## 1. Main result: the thesis tables can be reproduced, but not from the cleaned data as it stands

| | Thesis | Thesis education coding | Corrected coding (data as left) |
| --- | --- | --- | --- |
| Table 2, pooled, lambda 1.0 | 7.991 (1.689) | 7.991 (1.689) | 8.534 (1.691) |
| Table 3, pre-2008, lambda 1.2 | 8.985 (2.199) | 8.985 (2.199) | 9.683 (2.209) |
| Table 3, post-2008, lambda 0.0 | 3.410 (2.538) | 3.410 (2.538) | 3.732 (2.549) |
| Table 10 log-likelihoods (power form) | -78,378,424 / -48,335,999 / -29,693,306 | identical | differ |

The cleaned data was rebuilt on 28 April 2026 with a corrected education coding, three days before
submission. Every regression table had been estimated before that, on the earlier coding, and was not re-run.
The corrected-coding column holds lambda at the thesis values; lambda has not been re-optimised.

## 2. Timeline

| Date (2026) | Event | Evidence |
| --- | --- | --- |
| 21 Mar | Cleaning script with `educ` treated as years of schooling | `code/1__SCF_Cleaning_PipeLine - Imputation Fixed.do` |
| 31 Mar | Education changed to `educ==12`, `==13`, `==14`; internet variable added. Data rebuilt. Blocks B2, D, E and RA5-RA11 run | `code/Modified/1__...Imputation Fixed.do`; logs dated 31 Mar |
| 23-26 Apr | Block B, Block C, RA3, RA4, Item4a, Item4b, Item5 run on the same data | logs |
| 28 Apr, 19:34-19:42 | Data rebuilt with `edcl`; internet variable no longer kept | `code/1__SCF_Cleaning_PipeLine.do`; all dataset timestamps |
| 30 Apr | Block A re-run (Table 1, scatter and time-series figures) | `block_a.log` |
| 1 May | Gains/losses correlation and VIF check; thesis PDF | `asymmetric_learning_fix.log` |

## 3. Where each exhibit comes from

Confirmed by reproduction: Tables 2, 3, 10 (power form) and the LR statistic. The rest is read from file names,
dates and log contents, and is to be confirmed in Step 0.2.

| Exhibit | Script in `code/Modified/` | Log in `output/Modified/` | Data state |
| --- | --- | --- | --- |
| Table 1; Figures 1, 2, 7 | Block_A | block_a.log, 30 Apr | corrected |
| Figures 3, 4; grid search | Block_B | block_b.log, 25 Apr | thesis coding |
| Table 2 | Block_B2 | block_b2.log, 31 Mar | thesis coding |
| Table 3; Figures 5, 6 | Block_C | block_c.log, 26 Apr | thesis coding |
| LR = 162.01; Table 4 | Block_C, section now commented out | none: the saved 25 Mar log shows 131.62, 119.22, 94.70, 77.87 | thesis coding |
| Table 5; Figure 8 | Item5 | item5_heterogeneity.log, 25 Apr | thesis coding, except Panel D's N column |
| Table 6 | Block_D; Asymmetric Learning Fix | block_d.log, 31 Mar; fix log, 1 May | thesis coding; correlations on corrected data |
| Tables 7, 8 | Block_E | block_e.log, 31 Mar | thesis coding |
| Table 9 | RA3 | RA_3.log, 23 Apr | thesis coding |
| Table 10 | Item4a | item4a_alt_forms.log, 23 Apr | thesis coding |
| Table 11 | a Python script that is not in the folder | results CSV only | unknown |
| Footnotes 1, 2, 3, 9; marginal effects | RA5, RA8, RA10, RA11, RA6 | 31 Mar | thesis coding |

## 4. Problems found

1. **Education dummies are miscoded in every regression table.** In the extract, `EDUC` is a category code
   from -1 to 14 in all waves (12 bachelor's, 13 master's, 14 doctorate or professional), not years of schooling.
   The thesis dummies are therefore bachelor's, master's and doctorate against everyone without a degree.
   The thesis text says the coding was corrected; the tables were not re-estimated. Table 5 Panel D reports
   coefficients from the old groups next to sample sizes from the new ones (the log gives 24,255 / 10,641 /
   5,618 / 3,961 households per implicate, not 3,732 / 10,512 / 10,010 / 20,219).
2. **The risk-tolerance coefficient has the wrong sign because of a variable abbreviation.** Block_B2 creates
   `risktol = 5 - risk_tolerance` but estimates `oprobit risk_tol ...`. No variable `risk_tol` exists (the log's
   `ds risk*` lists only `risk_tolerance` and `risky_share`), so Stata matched the abbreviation to
   `risk_tolerance`, the raw X3014 in which 1 is "substantial risk" and 4 is "no risk". The reported -1.328
   is on that reversed scale. On the scale the thesis describes it is +1.328 with the same standard error:
   the expected sign, still not significant. The negative education coefficients in Table 2, column 3, are
   the same reversal. Confirm.
3. **Dollar amounts are deflated twice.** The summary extract is already in 2022 dollars. The cleaning script
   treats it as nominal and multiplies again by CPI(2019)/CPI(wave). 1989 amounts are 2.3 to 2.4 times too large
   (2007: 1.4 to 1.5; 2019: 1.16 to 1.18), so Table 1's dollar figures are overstated and the two income terms carry a wave-specific
   distortion. The liquid-asset terms are interacted with year and are almost unaffected; the sample rule
   and all participation indicators except the retirement one are unaffected. Size of the effect on beta: not yet measured.
4. **Retirement participation is contaminated.** Retirement equity is built as total equity minus direct
   stocks minus stock mutual funds, with the first two from the extract (2022 dollars, deflated again) and
   the third from the full file (nominal, deflated once). The residual is positive for anyone with stock
   mutual funds, and it also contains trusts, annuities and managed accounts. Against the Fed's own `RETEQ`,
   16.5% of the thesis's retirement participants in 1989 and 6.5% in 2007 hold no retirement equity. The
   error shrinks over time, which matters for Tables 7 and 8 and for the account-type test in Step 5.4.
   Total and taxable participation match the extract exactly.
5. **The LR statistic of 162.01 is unweighted.** It reproduces exactly from probits without weights on
   implicate 1, with the pooled model at lambda 0.6 (an earlier optimum) rather than 1.0. Footnote 6's
   explanation (population-weighted likelihoods) does not describe it. With weights rescaled to mean one
   and lambda 1.0 the statistic is 161.53, which is a coincidence. Table 4 presumably has the same basis;
   no saved log contains its numbers. This answers Step 0.4.
6. **The equality and monotonicity tests use implicate 1 only.** Table 6: `block_d.log` shows the test after a
   probit on `implicate == 1` (chi2 0.02, p 0.8763). Table 9: RA3 does the same. This answers Step 0.5.
7. **`has_dc_pension` is `THRIFT > 0`**, employer account-type plans only. IRAs are not included, although the
   thesis and the plan call it DC/IRA holding (1989: 25% thrift, 32% IRA/Keogh, 46% either).
8. **The sample differs slightly across implicates** (44,471 to 44,477), because the positive-liquid-assets
   rule is applied to each implicate separately.
9. **Process.** The cleaning script was run eleven times by hand, editing the year each time. The Shiller
   series was built by hand in Excel. Raw files were re-saved. Paths are absolute. Lambda values are
   hard-coded, with comments that still describe earlier values.
10. **Missing.** The Python bootstrap script behind Table 11. The internet variable is not in the cleaned data as left.
11. **Minor.** Table 3's control rows (implicate 1) differ slightly from a fit at the stated lambda
    (some college, pre-2008: 0.394 in the thesis, 0.425 here) although the experience rows match.

12. **Return timing is one year behind the description (added 20 Nov).** In the hand-built series, the row
    labelled y holds the return from January y-1 to January y. The code takes row t-1 as the most recent
    return for a survey in year t, so histories end in January of the year before the survey. For the 2010
    wave the most recent return is -35.6% (2008); the 2009 rebound of +29.8% is in nobody's history. The
    thesis text says histories run to the year before the survey. Malmendier and Nagel's code uses the same
    indexing, but their return file is not in the package, so their labelling cannot be checked from it.
13. **`supas.dta` is not Malmendier and Nagel's data** (added 20 Nov). It is an unrelated teaching dataset
    (years of education and wages by region and year of birth) that sat next to their code in the old folder.

## 5. What this changes in the plan

- **Gate 0.** The target is the thesis coding. Build the education coding as a switch and reproduce the
  thesis first; `reproduce_thesis_core.py` is the reference.
- **Phase 1 gains five fixes** ahead of Step 1.1: education coding, single deflation, risk-tolerance scale,
  retirement equity from `RETEQ`, return timing. Apply them one at a time and record each in a bridge table.
- **Steps 0.4 and 0.5** are answered, subject to a Stata confirmation.
- **Step 0.3.** A hand-written weighted probit takes 0.18 seconds per cold-start fit on a small two-core
  machine (N = 44,473, 97 regressors), so the 305,000-fit bootstrap is about 15 core-hours before warm starts.
- **Step 1.5.** The control to replace is thrift-plan holding, not DC/IRA holding.
- **Step 5.4.** The thesis Table 8 pattern should not be relied on until the retirement indicator is rebuilt.
