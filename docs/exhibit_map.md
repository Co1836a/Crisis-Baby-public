# Exhibit map: from the thesis to writing-sample version 1

Step A1 of decision 112. One row for every table, figure and in-text number of the thesis
(`paper/Initial Latex/main (6).tex`; "Lines" are its line numbers): the file and row of `output/tables`
that replaces it, "dropped", or "to add" where no source exists yet.

This file is written by `python code/03_output/exhibit_map.py`. No number in a "Version 1" column is
typed: each is looked up in `output/tables` or `config/config.do` when the script runs. Standard errors
are the replicate-weight ones unless a row says "model". Step A2 turns the same look-ups into
`paper/numbers.tex` and the LaTeX tables.

In-text rows: 84 replaced from `output/tables`, 10 from `config/config.do`, 0 to add, 23 dropped, 16 citations, 8 wording only.

## Choices made by H. Chen, 5 December 2026 (decision 113)

1. **Pooled marginal effect** (1.83 and 8.1 pp in the thesis). The pre-2008 marginal effect and standardised effect are quoted instead: the headline is that the pre-2008 effect replicates. No pooled row is estimated.
2. **Control rows of Tables 2, 3, 6 and 7.** The main tables show the experience coefficient, the pension control and "controls: yes"; the control coefficients before and after 2008 are in the probit-scale appendix table.
3. **Pseudo R2.** Not reported, in text or tables; the tables report N.
4. **Lambda of Figures 1, 2 and 7.** The pooled chosen lambda, read from `lambda_choice.csv`; the same lambda in both panels of Figure 7.
5. **Tables 7 and 8.** One account-split table with pooled and pre-2008 columns only. After 2008: one sentence with the lambda sets, and no coefficient, since no searched-lambda interval exists for these outcomes.
6. **Internet interaction** (Section 6.4 and footnote 9). Dropped with the passages on why the effect changed; it belongs to the mechanisms work.
7. **Correlation and VIF of gains and losses.** Dropped; the post-2008 row of `tests_rubin.csv` shows that the split is not informative.

## Added in step A2

`code/02_analysis/21_summary.do` (with its Python twin) writes `output/tables/summary.csv`: thesis Table 1 on
the corrected data, participation by wave, the series and correlations behind Figures 1, 2 and 7, and the
real return of 2008. With it every row of the map has its source; the literature numbers are checked
against the published sources in step A3.

## The literature numbers after step A3 (decision 116)

The rows marked "citation" below were checked on 6 December 2026. The numbers that stay are in
`config/literature.csv` and reach the text as macros of `paper/numbers_literature.tex`.

| Thesis lines | Number | Outcome |
| --- | --- | --- |
| 62, 79, 249, 883, 934 | Malmendier and Nagel: lambda of about 1.3 | kept: 1.325 (0.209), Table III, column (ii) |
| 75, 96, 925 | their sample, 1960 to 2007 | kept |
| 96, 208 | their lambda "about 1.2 to 1.7" and "1.1 to 1.7" | corrected: 1.166 to 1.924 over Tables II to IV (1.2 to 1.9) |
| 262 | their risk-tolerance lambda "1.4 to 1.7" | corrected: 1.433 and 1.834 (Table II); the text quotes column (ii), 6.692 (1.180) at 1.433 |
| 132 | 34.2 per cent; 0.071 and 0.900; 1.826 | kept (Table I); the share is of liquid assets, which the text now says |
| 134 | 6.2 to 11.9 per cent | kept, as the 10th and 90th percentiles at lambda 1.5 (the thesis called it the interquartile range) |
| 171, 179 | "replicates Figure I" | reworded: their Figure I plots log participation against the 50-year minus the 20-year average return |
| 92 | 75 per cent without stocks in 1983 (Haliassos and Bertaut) | 75 per cent kept from the abstract; the year dropped; article not read |
| 92 | 50 per cent more likely (Guiso and others) | number removed; not checked against the article |
| 98 | 0.8 per cent (Malmendier and Shen) | number removed; not checked against the article |
| 100 | 0.6 percentage point (Giglio and others) | number removed; the NBER summary of the working paper gives about 0.7 |
| 907 | loss-aversion parameter 2.25 | passage dropped (plan Step 1.8) |

The 23 Malmendier and Nagel numbers were read twice, independently, from the authors' final manuscript, and
then checked by H. Chen against the published article (QJE 126(1), Tables I to IV and the 10.2 pp sentence
on p. 392), all on 6 December 2026: all match (decision 117).

## Tables

| Thesis table | Title (short) | Lines | Version 1 | Source |
| --- | --- | --- | --- | --- |
| 1 | Summary statistics | 137-169 | kept, on the corrected data; each statistic is the mean over the five implicates | `summary.csv` [table=stats] (`21_summary.do`) |
| 2 | Experienced returns and risk taking (three outcomes) | 281-324 | kept; risk tolerance stays in it (decision 112); a column for the risky share of all households is added | `replicate_se.csv` [participation_pooled, risky_share_pooled, share_all_pooled, risk_tolerance_pooled]: b, se_rep, lambda, n_imp1; thesis-control rows from `risky_share.csv`. Of the controls only the pension control is shown, from `pension_control.csv` (decision 113) |
| 3 | Before and after 2008 | 346-382 | kept and widened: each period at its own lambda and at the common one, the set of lambdas the data allow, and the interval with lambda searched next to every post-2008 number | `replicate_se.csv` [participation_pre, participation_post, participation_pre_common, participation_post_common]; `bootstrap.csv`; `lambda_profile.csv`; pension control from `pension_control.csv` |
| 4 | Placebo break dates | 429-450 | dropped (decision 112) |  |
| 5 | Lambda across subsamples | 466-518 | dropped (decision 112) |  |
| 6 | Gains and losses, pooled | 580-617 | kept; the difference with its interval, and the pre-2008 column, are added | `tests_rubin.csv` [table=gains_losses] |
| 7 | Account type, pooled | 633-665 | kept, merged with Table 8: pooled and pre-2008 columns (decision 113) | `replicate_se.csv` [taxable_pooled, taxable_pre, retirement_pooled, retirement_pre]; common-lambda rows from `lambda_rule.csv` [item=thesis] |
| 8 | Account type before and after 2008 | 670-692 | pre-2008 columns go into Table 7; post-2008 is one sentence with the lambda sets (decisions 70 and 113) | `lambda_profile.csv` [taxable, retirement; post] |
| 9 | Step function | 716-752 | kept; tests combined over five implicates | `tests_rubin.csv` [table=step_function] |
| 10 | Weighting forms | 774-801 | kept; gaps in log points on normalised weights | `likelihoods.csv` [table=forms]; `lambda_choice.csv` [form=exp, hyp] |
| 11 | Bootstrap | 830-861 | replaced by the 1,000-draw bootstrap, with the after-minus-before rows | `bootstrap.csv`; group counts from `bootstrap_draws.csv` |

## Figures

| Thesis figure | Title (short) | Lines | Version 1 | Source |
| --- | --- | --- | --- | --- |
| 1 | Participation and experienced returns, old minus young, by wave | 173-180 | redrawn by code | `summary.csv` [table=wave: old_minus_young; table=corr]. Drawn at the pooled chosen lambda (decision 113) |
| 2 | Mean experienced return over time | 184-191 | redrawn by code | `summary.csv` [table=wave, experience, mean] |
| 3 | Participation: log-likelihood by lambda | 251-258 | redrawn: mean of five implicates, normalised weights, grid from -1 | `lambda_profile.csv` [power, participation, pooled] |
| 4 | Coefficient by lambda, three outcomes | 264-271 | redrawn, five-implicate mean | `lambda_profile.csv`: beta_mean5 [participation, risky_share, risk_tolerance] |
| 5 | Log-likelihood by lambda, before and after 2008 (standardised) | 392-399 | redrawn on the raw scale: log points below each period's best, with the 1.92 line (plan Step 2.6) | `lambda_profile.csv` [power, participation, pre and post] |
| 6 | Coefficient by lambda, before and after 2008 | 401-408 | redrawn | `lambda_profile.csv`: beta_mean5 [participation, pre and post] |
| 7 | Old-minus-young scatter, before and after 2008 | 412-419 | redrawn by code | as Figure 1; the same lambda in both panels (decision 113) |
| 8 | Lambda by rolling three-wave window | 524-536 | dropped (decision 112) |  |
| A1 | Risky share: R2 by lambda | 1095-1102 | redrawn as a log-likelihood (R2 is not stored) | `lambda_profile.csv` [power, risky_share, pooled] |
| A2 | Risk tolerance: log-likelihood by lambda | 1104-1111 | redrawn | `lambda_profile.csv` [power, risk_tolerance, pooled] |

## New in version 1 (not in the thesis)

| Exhibit | Source |
| --- | --- |
| Appendix: what changed since the thesis (three tables: participation, the other regressions, the descriptive numbers) | `bridge_table.csv`; the change of pension control from `pension_control.csv`; the change of standard errors from `replicate_se.csv`; descriptive numbers and the Figure 1 correlation from `summary.csv`, against `config/thesis_targets.csv` |
| Age profiles before and after 2008 (Step 2.1) | `age_profiles.csv` |
| Strength at a fixed lambda and the standardised effect (Step 2.2) | `strength.csv` |
| Pension control: holding, eligibility, offer, none (Step 1.5) | `pension_control.csv` |
| Standard errors: model, clustered, replicate-weight (Step 1.4) | `replicate_se.csv` |
| Probit scale, appendix (Step 1.7) | `probit_scale.csv` |

## In-text numbers

### Title page and abstract

| Line | Thesis | Version 1 | Source |
| --- | --- | --- | --- |
| 40-48 | cover page (candidate number, course, word count) | a dated title page that names the paper as the thesis, revised and corrected (decision 112) |  |
| 62 | eleven waves, 1989-2019 | 11 waves, 1989-2019 | `config/config.do`: waves |
| 62 | 1.83 points of participation per point of experienced return; 8.1 pp gap between p10 and p90 (pooled) | before 2008: marginal effect 2.799 (0.622); p10-p90 gap of the experienced return 3.3 points; standardised effect 9.3 points (2.1), 5.0 to 14.5 with lambda searched | `strength.csv` [panel=standardised, model=split, item=own, stat=ame_pre]: est, se_rep; `strength.csv` [panel=standardised, model=split, item=own, stat=spread_pre]: est; `strength.csv` [panel=standardised, model=split, item=own, stat=delta_pre]: est, se_rep; `strength.csv` [panel=bootstrap, model=split, item=search, stat=delta_pre_p2.5]: est; `strength.csv` [panel=bootstrap, model=split, item=search, stat=delta_pre_p97.5]: est. the pre-2008 values replace the pooled ones (decision 113) |
| 62 | pooled lambda 1.0 | 1.1; within 1.92 of the best: 0.9 to 1.4; bootstrap 95% range 0.7 to 1.5 | `lambda_choice.csv` [form=power, outcome=participation, sample=pooled, rule=sum5]: param; `lambda_profile.csv` [power, participation, pooled]: grid points within 1.92 of the best (mean of five implicates); `bootstrap.csv` [sample=pooled, stat=lam_sum5_p2.5]: value; `bootstrap.csv` [sample=pooled, stat=lam_sum5_p97.5]: value |
| 62 | Malmendier and Nagel's lambda of approximately 1.3 | citation, unchanged | `paper/numbers_literature.tex`, checked against the source |
| 62 | "does not extend to the risky asset share or self-reported risk tolerance" | risky share of participants -0.216 (0.079) at lambda -0.6; risk tolerance 2.560 (0.896) at lambda 1.7: risk tolerance now has their sign and is significant, at under half the size of their coefficient, and returns to the main table (decisions 112, 117) | `replicate_se.csv` [spec=risky_share_pooled]: b, se_rep, lambda; `replicate_se.csv` [spec=risk_tolerance_pooled]: b, se_rep, lambda |
| 62 | pre-crisis lambda 1.2 | 1.2; within 1.92 of the best: 0.9 to 1.5; bootstrap 95% range 0.7 to 1.7 | `lambda_choice.csv` [form=power, outcome=participation, sample=pre, rule=sum5]: param; `lambda_profile.csv` [power, participation, pre]: grid points within 1.92 of the best (mean of five implicates); `bootstrap.csv` [sample=pre, stat=lam_sum5_p2.5]: value; `bootstrap.csv` [sample=pre, stat=lam_sum5_p97.5]: value |
| 62 | post-2008 bootstrap: lambda about 2.5 in 51% of draws, 0 in 42%, 7% elsewhere | of 1,000 draws, 170 choose lambda below 0, 261 from 0 to 1 and 569 above 1 (0 exactly 0); 8.0% sit on the lower edge of the grid; 95% range -1.0 to 2.95; in the full sample, within 1.92 of the best: -1.0 to -0.5; 0.4 to 0.9; 1.4 to 4.9 | `bootstrap_draws.csv` [post]: lam_sum5, counted; `bootstrap.csv` [sample=post, stat=lam_sum5_p2.5]: value; `bootstrap.csv` [sample=post, stat=lam_sum5_p97.5]: value; `lambda_profile.csv` [power, participation, post]: grid points within 1.92 of the best (mean of five implicates) |
| 62 | post-2008 coefficient: bootstrap 95% interval -5.70 to 8.83 | -24.58 to 19.77 with lambda searched; 0.21 to 17.10 at the fixed lambda of 2.2 | `bootstrap.csv` [sample=post, stat=beta_chosen_p2.5]: value; `bootstrap.csv` [sample=post, stat=beta_chosen_p97.5]: value; `bootstrap.csv` [sample=post, stat=beta_full_p2.5]: value; `bootstrap.csv` [sample=post, stat=beta_full_p97.5]: value; `lambda_choice.csv` [form=power, outcome=participation, sample=post, rule=sum5]: param |
| 62 | placebo break dates: LR statistics "within a narrow range of the 2008 value" | **dropped.** Table 4 is dropped (decision 112) |  |
| 62 | gains 8.06, losses 7.87; p = 0.876 for equality | gains 9.826 (3.123), losses 3.980 (4.410); gains minus losses 5.845 (6.642), 95% interval -7.20 to 18.89, p = 0.379 | `tests_rubin.csv` [table=gains_losses, sample=pooled, spec=asymmetric, item=gains]: b, se; `tests_rubin.csv` [table=gains_losses, sample=pooled, spec=asymmetric, item=losses]: b, se; `tests_rubin.csv` [table=gains_losses, sample=pooled, spec=asymmetric, item=gains_minus_losses]: b, se, lo, hi, p. model (robust) standard errors: decision 91 |
| 62 | "more strongly through retirement than taxable participation, with both channels weakening post-2008" | taxable 2.538 (1.374) at lambda 0.6; retirement 6.165 (1.303) at lambda 1.5; different lambdas, so not comparable as they stand (decision 70) | `replicate_se.csv` [spec=taxable_pooled]: b, se_rep, lambda; `replicate_se.csv` [spec=retirement_pooled]: b, se_rep, lambda. after 2008 the split cannot be read: the claim goes |

### 1. Introduction

| Line | Thesis | Version 1 | Source |
| --- | --- | --- | --- |
| 75 | Malmendier and Nagel's sample, 1960 to 2007 | citation, unchanged | `paper/numbers_literature.tex`, checked against the source |
| 75 | 2008: "roughly 37 per cent" off the real value of the S&P 500 | -35.6 per cent: the real total return of calendar year 2008 | `summary.csv` [table=returns, sample=2008, variable=real_return, stat=value]: value; `config/config.do`: crisis_year |
| 77 | eleven waves, 1989 to 2019 | 11 waves, 1989 to 2019 | `config/config.do`: waves |
| 79 | beta = 7.99, t = 4.73 | 7.735 (1.610), t = 4.80, at lambda 1.1 | `replicate_se.csv` [spec=participation_pooled]: b, se_rep; t = coefficient / standard error; `replicate_se.csv` [spec=participation_pooled]: lambda |
| 79 | 1.83 percentage points; 8.1 pp gap | before 2008: marginal effect 2.799 (0.622); p10-p90 gap of the experienced return 3.3 points; standardised effect 9.3 points (2.1), 5.0 to 14.5 with lambda searched | `strength.csv` [panel=standardised, model=split, item=own, stat=ame_pre]: est, se_rep; `strength.csv` [panel=standardised, model=split, item=own, stat=spread_pre]: est; `strength.csv` [panel=standardised, model=split, item=own, stat=delta_pre]: est, se_rep; `strength.csv` [panel=bootstrap, model=split, item=search, stat=delta_pre_p2.5]: est; `strength.csv` [panel=bootstrap, model=split, item=search, stat=delta_pre_p97.5]: est. decision 113 |
| 79 | pooled lambda 1.0 | 1.1; within 1.92 of the best: 0.9 to 1.4; bootstrap 95% range 0.7 to 1.5 | `lambda_choice.csv` [form=power, outcome=participation, sample=pooled, rule=sum5]: param; `lambda_profile.csv` [power, participation, pooled]: grid points within 1.92 of the best (mean of five implicates); `bootstrap.csv` [sample=pooled, stat=lam_sum5_p2.5]: value; `bootstrap.csv` [sample=pooled, stat=lam_sum5_p97.5]: value |
| 79 | approximately 1.3 (Malmendier and Nagel) | citation, unchanged | `paper/numbers_literature.tex`, checked against the source |
| 81 | pre-crisis lambda 1.2 | 1.2; within 1.92 of the best: 0.9 to 1.5; bootstrap 95% range 0.7 to 1.7 | `lambda_choice.csv` [form=power, outcome=participation, sample=pre, rule=sum5]: param; `lambda_profile.csv` [power, participation, pre]: grid points within 1.92 of the best (mean of five implicates); `bootstrap.csv` [sample=pre, stat=lam_sum5_p2.5]: value; `bootstrap.csv` [sample=pre, stat=lam_sum5_p97.5]: value |
| 81 | lambda about 2.5 in 51% of resamples, 0 in 42% | of 1,000 draws, 170 choose lambda below 0, 261 from 0 to 1 and 569 above 1 (0 exactly 0); 8.0% sit on the lower edge of the grid; 95% range -1.0 to 2.95; in the full sample, within 1.92 of the best: -1.0 to -0.5; 0.4 to 0.9; 1.4 to 4.9 | `bootstrap_draws.csv` [post]: lam_sum5, counted; `bootstrap.csv` [sample=post, stat=lam_sum5_p2.5]: value; `bootstrap.csv` [sample=post, stat=lam_sum5_p97.5]: value; `lambda_profile.csv` [power, participation, post]: grid points within 1.92 of the best (mean of five implicates) |
| 81 | bootstrap interval -5.70 to 8.83 | -24.58 to 19.77 with lambda searched; 0.21 to 17.10 at the fixed lambda of 2.2 | `bootstrap.csv` [sample=post, stat=beta_chosen_p2.5]: value; `bootstrap.csv` [sample=post, stat=beta_chosen_p97.5]: value; `bootstrap.csv` [sample=post, stat=beta_full_p2.5]: value; `bootstrap.csv` [sample=post, stat=beta_full_p97.5]: value; `lambda_choice.csv` [form=power, outcome=participation, sample=post, rule=sum5]: param |
| 81 | placebo sentence; "not portable to narrow cohort- or education-specific subsamples" | **dropped.** Tables 4 and 5 are dropped (decision 112) |  |
| 83 | gains 8.06, losses 7.87; Wald p = 0.876 | gains 9.826 (3.123), losses 3.980 (4.410); gains minus losses 5.845 (6.642), 95% interval -7.20 to 18.89, p = 0.379 | `tests_rubin.csv` [table=gains_losses, sample=pooled, spec=asymmetric, item=gains]: b, se; `tests_rubin.csv` [table=gains_losses, sample=pooled, spec=asymmetric, item=losses]: b, se; `tests_rubin.csv` [table=gains_losses, sample=pooled, spec=asymmetric, item=gains_minus_losses]: b, se, lo, hi, p |
| 83 | retirement 6.29 (t = 3.62); taxable 3.28 (t = 1.95) | retirement 6.165 (t = 4.73) at lambda 1.5; taxable 2.538 (t = 1.85) at lambda 0.6 | `replicate_se.csv` [spec=retirement_pooled]: b; t = coefficient / standard error; `replicate_se.csv` [spec=retirement_pooled]: lambda; `replicate_se.csv` [spec=taxable_pooled]: b; `replicate_se.csv` [spec=taxable_pooled]: lambda |

### 2. Literature review

| Line | Thesis | Version 1 | Source |
| --- | --- | --- | --- |
| 92 | 75 per cent of households without stocks in 1983; 50 per cent (trust) | citation, unchanged | `paper/numbers_literature.tex`, checked against the source |
| 96 | 1960 to 2007; lambda of about 1.2-1.7 (Malmendier and Nagel) | citation, unchanged | `paper/numbers_literature.tex`, checked against the source |
| 98 | 0.8 per cent (Malmendier and Shen) | citation, unchanged | `paper/numbers_literature.tex`, checked against the source |
| 100 | 0.6-percentage-point (Giglio and others) | citation, unchanged | `paper/numbers_literature.tex`, checked against the source |

### 3. Data

| Line | Thesis | Version 1 | Source |
| --- | --- | --- | --- |
| 115 | eleven waves, 1989 to 2019; twelve years of post-crisis data; sample begins in 1989 | 11 waves, 1989 to 2019 | `config/config.do`: waves |
| 117 | five implicates; heads aged 25-75 | ages 25 to 75 | `config/config.do`: age_min, age_max |
| 119 | risk tolerance coded from 1 (no risk) to 4 (substantial risk) | stays: it is now true of the variable in the regression (risk_scale = corrected) |  |
| 121 | constant September 2019 dollars, CPI-U-RS; winsorised at the 1st and 99th percentiles | dollars of the Fed's extract (extract_2025usd), not deflated again; winsorising stays (`02_clean_scf.do`) | `config/config.do`: extract_vintage |
| 123 | Shiller's data from 1871; histories of up to 75 years | oldest head 75 | `config/config.do`: age_max |
| 130 | 44,473 household-implicate observations per wave; eleven surveys, 1989 and 2019; ages 25 to 75 | 44,473 households in implicate 1 (sentence reworded: plan Step 1.8) | `replicate_se.csv` [spec=participation_pooled]: n_imp1 |
| 132 | mean age 48.4; liquid assets $39,303 (median $7,469); income $149,099 (median $101,573) | age 48.4; liquid assets $32,717 (median $5,999); income $121,542 (median $83,251) | `summary.csv` [table=stats, sample=all, variable=age, stat=mean]: value; `summary.csv` [table=stats, sample=all, variable=real_liq, stat=mean]: value; `summary.csv` [table=stats, sample=all, variable=real_liq, stat=p50]: value; `summary.csv` [table=stats, sample=all, variable=real_income, stat=mean]: value; `summary.csv` [table=stats, sample=all, variable=real_income, stat=p50]: value. dollars of the extract; mean over the five implicates |
| 132 | participation 54.1 per cent | 54.2 per cent | `summary.csv` [table=stats, sample=all, variable=stock_participation, stat=mean]: value |
| 132 | 34.2 per cent, 1960-2007; 0.071 and 0.900; 1.826 (Malmendier and Nagel) | citation, unchanged | `paper/numbers_literature.tex`, checked against the source |
| 132 | by wave: participation 60.8% (2001), 55.5% (2019); taxable 33.5% (2001), about 20 per cent (2010); 1980 | participation highest in 2007 at 60.5 per cent, 55.5 in the last wave; taxable highest in 2001 at 33.0 per cent, 20.2 in the first post-2008 wave | `summary.csv` [wave, stock_participation, mean]: highest, first, first post-2008 and last wave; `summary.csv` [wave, taxable_participation, mean]: highest, first, first post-2008 and last wave |
| 132 | risky share: mean 0.450, p10 0.075, p90 0.880; risk tolerance 1.87 | risky share: mean 0.451, p10 0.076, p90 0.880; risk tolerance 1.87 | `summary.csv` [table=stats, sample=participants, variable=risky_share, stat=mean]: value; `summary.csv` [table=stats, sample=participants, variable=risky_share, stat=p10]: value; `summary.csv` [table=stats, sample=participants, variable=risky_share, stat=p90]: value; `summary.csv` [table=stats, sample=all, variable=risktol, stat=mean]: value |
| 134 | experienced return at lambda 1.5: mean 8.1 per cent, p10 6.1, p90 10.5 | at lambda 1.1: mean 8.2 per cent, p10 7.0, p90 9.8 | `summary.csv` [table=lambda, sample=pooled, variable=experience, stat=lambda]: value; `summary.csv` [table=stats, sample=all, variable=experience, stat=mean]: value; `summary.csv` [table=stats, sample=all, variable=experience, stat=p10]: value; `summary.csv` [table=stats, sample=all, variable=experience, stat=p90]: value |
| 134 | 6.2 to 11.9 per cent (Malmendier and Nagel); 1989; 1930s through the 1960s | citation, unchanged | `paper/numbers_literature.tex`, checked against the source |
| 171 | correlation 0.801 (old minus young, by wave); ages 60 and 40 | 0.572 over 11 waves, at lambda 1.1; old: over 60, young: 40 or younger | `summary.csv` [table=corr, sample=pooled, variable=old_minus_young, stat=corr]: value, n; `summary.csv` [table=lambda, sample=pooled, variable=experience, stat=lambda]: value; `config/config.do`: old_above, young_upto. the text around Figure 1 is softened, and the thesis value and this one stand side by side in the appendix table `bridge_descriptive` (instruction of 6 Dec) |
| 182 | Figure 2 described at lambda 1.5 (peak in 2001; 1990s; 2010 onward; 2019) | to rewrite from the redrawn figure, drawn at the pooled chosen lambda (decision 113) |  |

### 4. Empirical strategy

| Line | Thesis | Version 1 | Source |
| --- | --- | --- | --- |
| 208 | lambda of 1.1 to 1.7 (Malmendier and Nagel); lambda = 0 | citation, unchanged | `paper/numbers_literature.tex`, checked against the source |
| 214 | 49 age dummies (26-74, 25 omitted); eleven survey-year dummies; 22 wealth-year interactions | ages 25 to 75; 11 waves; parameters of the pooled probit: 97 | `config/config.do`: age_min, age_max; `likelihoods.csv` [table=forms, sample=pooled, form=power]: k |
| 214 | controls: DC/IRA holding; share of liquid assets in DC/IRA for the two other outcomes | eligibility for an employer plan (pension_control = eligibility); the share is dropped (decision 74) | `config/config.do`: pension_control |
| 220 | grid from 0.0 to 5.0 in steps of 0.1 (51 points) | -1 to 5 in steps of 0.1 (61 points) | `config/config.do`: lambda_min, lambda_step, lambda_n |
| 224 | 1989-2007 and 2010-2019; 2008-2009; 2007 | post-2008 waves start in 2010 | `config/config.do`: post_start |
| 228 | placebo break dates 1998, 2001, 2013 | **dropped.** Table 4 is dropped (decision 112) |  |
| 236 | Pension Protection Act of 2006 (third extension) | stays as motivation; no number of ours |  |

### 5.1 Baseline grid search

| Line | Thesis | Version 1 | Source |
| --- | --- | --- | --- |
| 247 | grid [0, 5] in steps of 0.1, first implicate | -1 to 5 in steps of 0.1 (61 points); rule: sum5 | `config/config.do`: lambda_min, lambda_step, lambda_n; `config/config.do`: lambda_rule |
| 249 | lambda 1.0 on implicate 1 | 1.1 (five implicates summed); implicate 1 alone 1.0 | `lambda_choice.csv` [form=power, outcome=participation, sample=pooled, rule=sum5]: param; `lambda_choice.csv` [form=power, outcome=participation, sample=pooled, rule=imp1]: param |
| 249 | pseudo R2 0.409 | **dropped.** pseudo R2 is not reported (decision 113) |  |
| 249 | footnote 1: implicate optima in [1.0, 1.3], average-log-likelihood optimum 1.2 (1.0 in the main text); "less than ten per cent" | best lambda of the five implicates: 1.0 to 1.1; five implicates summed: 1.1; coefficient at the two neighbouring grid points: 7.819 and 7.506 | `lambda_profile.csv` [power, participation, pooled]: best grid point of each implicate; `lambda_choice.csv` [form=power, outcome=participation, sample=pooled, rule=sum5]: param; `lambda_rule.csv` [outcome=participation, sample=pooled, item=below]: b; `lambda_rule.csv` [outcome=participation, sample=pooled, item=above]: b |
| 249 | approximately 1.3 (Malmendier and Nagel) | citation, unchanged | `paper/numbers_literature.tex`, checked against the source |
| 260 | risky share: nominal optimum 4.0, lambda = 0.0 used | chosen lambda -0.6; within 1.92: -1.0 to -0.1 | `lambda_choice.csv` [form=power, outcome=risky_share, sample=pooled, rule=sum5]: param; `lambda_profile.csv` [power, risky_share, pooled]: grid points within 1.92 of the best (mean of five implicates) |
| 262 | risk tolerance: optimum 2.4, lambda = 1.5 used | chosen lambda 1.7; within 1.92: 1.0 to 3.1 | `lambda_choice.csv` [form=power, outcome=risk_tolerance, sample=pooled, rule=sum5]: param; `lambda_profile.csv` [power, risk_tolerance, pooled]: grid points within 1.92 of the best (mean of five implicates) |
| 262 | 1.4-1.7 (Malmendier and Nagel) | citation, unchanged | `paper/numbers_literature.tex`, checked against the source |

### 5.2 Baseline regression results

| Line | Thesis | Version 1 | Source |
| --- | --- | --- | --- |
| 326-330 | implicate-1 coefficients 7.621, -0.250, -1.345 | **dropped.** estimates on implicate 1 alone are no longer reported |  |
| 326 | 7.991 (s.e. 1.689, t = 4.73, p < 0.01), lambda = 1.0 | 7.735 (1.610), t = 4.80, at lambda 1.1 | `replicate_se.csv` [spec=participation_pooled]: b, se_rep; t = coefficient / standard error; `replicate_se.csv` [spec=participation_pooled]: lambda |
| 326 | marginal effect 1.830 ("approximately 1.8"); p10-p90 spread about 4.4 pp; gap 8.1 pp | before 2008: marginal effect 2.799 (0.622); p10-p90 gap of the experienced return 3.3 points; standardised effect 9.3 points (2.1), 5.0 to 14.5 with lambda searched | `strength.csv` [panel=standardised, model=split, item=own, stat=ame_pre]: est, se_rep; `strength.csv` [panel=standardised, model=split, item=own, stat=spread_pre]: est; `strength.csv` [panel=standardised, model=split, item=own, stat=delta_pre]: est, se_rep; `strength.csv` [panel=bootstrap, model=split, item=search, stat=delta_pre_p2.5]: est; `strength.csv` [panel=bootstrap, model=split, item=search, stat=delta_pre_p97.5]: est. decision 113 |
| 326 | footnote 2: s.e. 1.689 to 1.840 when clustered (ratio 1.09); footnote 13 of the original | model 1.758, clustered 1.968 (ratio 1.12); the main standard error is the replicate-weight one, 1.610 | `replicate_se.csv` [spec=participation_pooled]: se_model, se_cluster; `replicate_se.csv` [spec=participation_pooled]: se_rep |
| 326 | pseudo R2 0.409 | **dropped.** pseudo R2 is not reported (decision 113) |  |
| 326 | DC pension coefficient 1.693 | eligibility coefficient 0.964 (0.023); the thesis control on the corrected data: 1.698 | `pension_control.csv` [table=coef, spec=eligibility, sample=pooled, item=own_lambda]: b_control, se_control; `pension_control.csv` [table=coef, spec=thesis, sample=pooled, item=main_lambda]: b_control |
| 328 | -0.171 (s.e. 0.220, t = -0.78), lambda = 0.0 | participants: -0.216 (0.079) at lambda -0.6, 95% interval -0.38 to -0.05 (a description: selected sample, lambda searched); all households, zeros included: 3.903 (0.946) at lambda 1.1 | `replicate_se.csv` [spec=risky_share_pooled]: b, se_rep, lambda, lo_rep, hi_rep; `replicate_se.csv` [spec=share_all_pooled]: b, se_rep, lambda |
| 328 | R2 0.282; DC/IRA share coefficient 0.369 | **dropped.** the control is dropped (decision 74); R2 is not reported (decision 113) |  |
| 330 | -1.328 (s.e. 1.031, t = -1.29), lambda = 1.5 | 2.560 (0.896) at lambda 1.7, 95% interval 0.80 to 4.32; with the thesis controls 1.521 | `replicate_se.csv` [spec=risk_tolerance_pooled]: b, se_rep, lambda, lo_rep, hi_rep; `risky_share.csv` [outcome=risk_tolerance, spec=thesis_controls, item=chosen]: b |
| 332 | footnote 3: without the DC control 6.718 (1.576), t = 4.26; pre 9.57 (t = 4.61); post -0.89 (t = -0.40) | no account-plan control, at the main lambdas: pooled 6.683 (1.704), before 10.264 (2.530), after 2008 7.147 (4.323) | `pension_control.csv` [table=coef, spec=none, sample=pooled, item=main_lambda]: b, se; `pension_control.csv` [table=coef, spec=none, sample=pre, item=main_lambda]: b, se; `pension_control.csv` [table=coef, spec=none, sample=post, item=main_lambda]: b, se. model (robust) standard errors |

### 5.3 Parameter stability (before and after 2008)

| Line | Thesis | Version 1 | Source |
| --- | --- | --- | --- |
| 339 | N = 23,686 (1989 to 2007) and 20,787 (2010 to 2019); 2008 or 2009 | 23,686 and 20,787 | `replicate_se.csv` [spec=participation_pre]: n_imp1; `replicate_se.csv` [spec=participation_post]: n_imp1 |
| 341 | lambda 1.2; 8.985 (s.e. 2.199, t = 4.09, p < 0.01) | lambda 1.2; 10.016 (2.256), t = 4.44; 95% interval with lambda searched 5.52 to 14.97 | `replicate_se.csv` [spec=participation_pre]: lambda, b, se_rep; t = coefficient / standard error; `bootstrap.csv` [sample=pre, stat=beta_chosen_p2.5]: value; `bootstrap.csv` [sample=pre, stat=beta_chosen_p97.5]: value |
| 341 | marginal effect 2.187 (s.e. 0.535, t = 4.09) | 2.799 (0.622) | `strength.csv` [panel=standardised, model=split, item=own, stat=ame_pre]: est, se_rep |
| 341 | footnote 4: why the pooled optimum (1.0) differs from the pre-crisis one (1.2); peaks near 0 and 2.5 | pooled 1.1, before 2008 1.2: one grid step apart; footnote to shorten or drop | `lambda_choice.csv` [form=power, outcome=participation, sample=pooled, rule=sum5]: param; `lambda_choice.csv` [form=power, outcome=participation, sample=pre, rule=sum5]: param |
| 343 | lambda 0.0; 3.410 (s.e. 2.538, t = 1.34) | chosen lambda 2.2: 8.610 (3.402), never quoted without the searched-lambda interval -24.58 to 19.77; at lambda 0: -0.131 (2.595, model s.e.) | `replicate_se.csv` [spec=participation_post]: lambda, b, se_rep; `bootstrap.csv` [sample=post, stat=beta_chosen_p2.5]: value; `bootstrap.csv` [sample=post, stat=beta_chosen_p97.5]: value; `lambda_rule.csv` [outcome=participation, sample=post, item=thesis]: b, se |
| 343 | marginal effect 0.705 (s.e. 0.524, t = 1.34), "one-third of the pre-2008 value" | 2.141 (0.843) at lambda 2.2; standardised effect 4.5 points after against 9.3 before 2008; difference with lambda searched -19.0 to 1.8, smaller after 2008 in 94.3% of draws | `strength.csv` [panel=standardised, model=split, item=own, stat=ame_post]: est, se_rep, lambda; `strength.csv` [panel=standardised, model=split, item=own, stat=delta_post]: est; `strength.csv` [panel=standardised, model=split, item=own, stat=delta_pre]: est; `strength.csv` [panel=bootstrap, model=split, item=search, stat=delta_diff_p2.5]: est; `strength.csv` [panel=bootstrap, model=split, item=search, stat=delta_diff_p97.5]: est; `strength.csv` [panel=bootstrap, model=split, item=search, stat=delta_diff_share_below_0]: est |
| 343 | footnote 5: pseudo R2 0.461 against 0.370; DC coefficient 1.910 against 1.551 | eligibility coefficient 0.882 before, 1.087 after 2008; pseudo R2 is not reported (decision 113) | `pension_control.csv` [table=coef, spec=eligibility, sample=pre, item=own_lambda]: b_control; `pension_control.csv` [table=coef, spec=eligibility, sample=post, item=own_lambda]: b_control |
| 343 | 51 per cent around 2.5, 42 per cent at the low mode, 7 per cent elsewhere; pre-crisis 1.2 | of 1,000 draws, 170 choose lambda below 0, 261 from 0 to 1 and 569 above 1 (0 exactly 0); 8.0% sit on the lower edge of the grid; 95% range -1.0 to 2.95; in the full sample, within 1.92 of the best: -1.0 to -0.5; 0.4 to 0.9; 1.4 to 4.9 | `bootstrap_draws.csv` [post]: lam_sum5, counted; `bootstrap.csv` [sample=post, stat=lam_sum5_p2.5]: value; `bootstrap.csv` [sample=post, stat=lam_sum5_p97.5]: value; `lambda_profile.csv` [power, participation, post]: grid points within 1.92 of the best (mean of five implicates) |
| 343 | s.e. 2.538 conditional on lambda = 0; bootstrap interval -5.70 to 8.83 | -24.58 to 19.77 with lambda searched; 0.21 to 17.10 at the fixed lambda of 2.2 | `bootstrap.csv` [sample=post, stat=beta_chosen_p2.5]: value; `bootstrap.csv` [sample=post, stat=beta_chosen_p97.5]: value; `bootstrap.csv` [sample=post, stat=beta_full_p2.5]: value; `bootstrap.csv` [sample=post, stat=beta_full_p97.5]: value; `lambda_choice.csv` [form=power, outcome=participation, sample=post, rule=sum5]: param |
| 388 | LR = 162.01 | 150.11 (mean of five implicates; 142.08 on implicate 1), 64 extra parameters; kept as a description | `likelihoods.csv` [table=split_lr, sample=all, form=power]: ll_mean5, ll_imp1, k |
| 390 | footnote 6: "population-weighted ... tens of millions" | rewritten: weights normalised to mean one (wgt_norm); a pseudo-likelihood with lambda searched, so no chi-squared distribution |  |
| 410 | rho = 0.778 before, 0.682 after 2008 | 0.446 before (7 waves), 0.843 after 2008 (4 waves): reported, not compared | `summary.csv` [table=corr, sample=pre, variable=old_minus_young, stat=corr]: value, n; `summary.csv` [table=corr, sample=post, variable=old_minus_young, stat=corr]: value, n. four points after 2008: the two correlations cannot carry a claim |

### 5.4 Placebo break tests

| Line | Thesis | Version 1 | Source |
| --- | --- | --- | --- |
| 426-456 | the whole subsection: LR 159.36, 148.70, 162.01, 127.61 (127.6 to 162.0; 159.4); lambdas 3.4, 3.4, 1.2, 1.0 before and 1.5, 0.2, 0.0, 2.1 after each cut (1998, 2001, 2008, 2013; 2010; 2009) | **dropped.** Table 4 is dropped (decision 112); step (3) of decision 111 replaces it later |  |

### 5.5 Heterogeneity in lambda

| Line | Thesis | Version 1 | Source |
| --- | --- | --- | --- |
| 463-568 | the whole subsection: rolling three-wave windows (0.6 to 3.1; 0.1, 0.3; 2.1), wealth quartiles (1.3, 0.9, 0.9, 1.4; 6.6 to 7.8), birth cohorts and education (25.9, -4.57, -8.05, 2,912, 20.7, -2.79, 12.1, 15.5) | **dropped.** Table 5 and Figure 8 are dropped (decision 112); step (3) of decision 111 replaces it later |  |

### 5.6 Asymmetric learning (gains and losses)

| Line | Thesis | Version 1 | Source |
| --- | --- | --- | --- |
| 575 | lambda = 1.0 for gains and losses | 1.1: the lambda of the participation probit of the same sample (decision 71) | `tests_rubin.csv` [table=gains_losses, sample=pooled, spec=asymmetric, item=gains]: lambda |
| 575 | footnote 7: a separate grid search for the asymmetric model gives 1.0 | **dropped.** no separate search is run (decision 71: the symmetric model is then the nested null) |  |
| 577 | symmetric baseline 7.991 (s.e. 1.689) | 7.735 (1.610), t = 4.80, at lambda 1.1 | `replicate_se.csv` [spec=participation_pooled]: b, se_rep; t = coefficient / standard error; `replicate_se.csv` [spec=participation_pooled]: lambda |
| 577 | gains 8.056 (s.e. 3.142, t = 2.56); losses 7.869 (s.e. 4.608, t = 1.71); ratio 0.98 | gains 9.826 (3.123), t = 3.15; losses 3.980 (4.410), t = 0.90; ratio 0.41 | `tests_rubin.csv` [table=gains_losses, sample=pooled, spec=asymmetric, item=gains]: b, se, stat; `tests_rubin.csv` [table=gains_losses, sample=pooled, spec=asymmetric, item=losses]: b, se, stat; losses / gains. model (robust) standard errors: decision 91 |
| 577 | both zero: chi2 = 21.72, p < 0.0001 | F = 9.72 on (2, 421), p = 0.0001 | `tests_rubin.csv` [table=gains_losses, sample=pooled, spec=asymmetric, item=joint_zero]: stat, df1, df2, p. D1 of Li, Raghunathan and Rubin |
| 577 | equality: chi2 = 0.024, p = 0.876 | gains minus losses 5.845 (6.642), t = 0.88, p = 0.379, 95% interval -7.20 to 18.89: no evidence of asymmetry, but moderate asymmetry cannot be ruled out | `tests_rubin.csv` [table=gains_losses, sample=pooled, spec=asymmetric, item=gains_minus_losses]: b, se, stat, p, lo, hi |
| 577 | pseudo R2 0.409 | **dropped.** pseudo R2 is not reported (decision 113) |  |
| 619 | pre-2008: gains 9.732 (s.e. 3.960, t = 2.46); losses 5.702 (s.e. 8.342, t = 0.68) | gains 10.396 (3.868), losses 9.011 (7.596); difference 1.384 (10.014), 95% interval -18.25 to 21.02 | `tests_rubin.csv` [table=gains_losses, sample=pre, spec=asymmetric, item=gains]: b, se; `tests_rubin.csv` [table=gains_losses, sample=pre, spec=asymmetric, item=losses]: b, se; `tests_rubin.csv` [table=gains_losses, sample=pre, spec=asymmetric, item=gains_minus_losses]: b, se, lo, hi |
| 619 | post-2008: rho = 0.913, VIF = 6.01 (pooled 0.717, 2.06); rho of the estimates -0.92; footnote 8: -90.03 and 92.12 | at lambda 2.2: gains 34.484 (17.865), losses 5.583 (4.870), difference 28.901 (18.937): not informative. The correlations and VIFs are dropped (decision 113) | `tests_rubin.csv` [table=gains_losses, sample=post, spec=asymmetric, item=gains]: lambda, b, se; `tests_rubin.csv` [table=gains_losses, sample=post, spec=asymmetric, item=losses]: b, se; `tests_rubin.csv` [table=gains_losses, sample=post, spec=asymmetric, item=gains_minus_losses]: b, se |

### 5.7 Account split

| Line | Thesis | Version 1 | Source |
| --- | --- | --- | --- |
| 630 | total 7.991 (s.e. 1.689); taxable 3.283 (s.e. 1.684, t = 1.95); retirement 6.288 (s.e. 1.738, t = 3.62) | taxable 2.538 (1.374) at lambda 0.6; retirement 6.165 (1.303) at lambda 1.5; both at the thesis lambda of 1.0: 2.320 (1.875) and 5.840 (1.853), model s.e. | `replicate_se.csv` [spec=taxable_pooled]: b, se_rep, lambda; `replicate_se.csv` [spec=retirement_pooled]: b, se_rep, lambda; `lambda_rule.csv` [outcome=taxable, sample=pooled, item=thesis]: lambda, b, se; `lambda_rule.csv` [outcome=retirement, sample=pooled, item=thesis]: b, se |
| 667 | pre-2008: taxable 5.218 (s.e. 2.174, t = 2.40); retirement 7.357 (s.e. 2.329, t = 3.16) | taxable 5.481 (1.808) at lambda 0.7; retirement 7.298 (2.019) at lambda 1.5 | `replicate_se.csv` [spec=taxable_pre]: b, se_rep, lambda; `replicate_se.csv` [spec=retirement_pre]: b, se_rep, lambda |
| 667 | post-2008: taxable 3.808 (s.e. 4.783, t = 0.80); retirement 1.412 (s.e. 4.586, t = 0.31) | no coefficient is quoted: one sentence with the lambdas the data allow (within 1.92 of the best), taxable -1.0 to -0.9; 0.2 to 0.8; 1.3 to 4.7 and retirement -1.0 to 5.0 | `lambda_profile.csv` [power, taxable, post]: grid points within 1.92 of the best (mean of five implicates); `lambda_profile.csv` [power, retirement, post]: grid points within 1.92 of the best (mean of five implicates). no searched-lambda interval exists for these outcomes (decisions 70 and 113) |
| 667 | retirement marginal effect 1.749 (s.e. 0.553, t = 3.16) to 0.292 (s.e. 0.948, t = 0.31) | **dropped.** no marginal effects are computed for the account split, and the post-2008 value cannot be read (decision 70) |  |
| 694 | "weakening ... pervasive across both account types"; Pension Protection Act of 2006 | **dropped.** plan Step 1.8: say that the effect changed, not why |  |

### 5.8 Step function and weighting forms

| Line | Thesis | Version 1 | Source |
| --- | --- | --- | --- |
| 701-710 | pooled thirds 0.46, 1.88, 3.36; S = 2, 3, 4; "three to seven times" | 0.454, 1.829, 2.600; most recent over earliest: 3.1 (halves), 5.7 (thirds), 5.9 (quarters) | `tests_rubin.csv` [table=step_function, sample=pooled, spec=thirds, item=segment1]: b; `tests_rubin.csv` [table=step_function, sample=pooled, spec=thirds, item=segment2]: b; `tests_rubin.csv` [table=step_function, sample=pooled, spec=thirds, item=segment3]: b; `tests_rubin.csv` [step_function]: most recent segment / earliest segment |
| 708-710 | equal weights rejected: chi2 = 11.1 to 17.9, p < 0.001 | F = 11.20, 6.79, 6.49 (halves, thirds, quarters); p = 0.0008, 0.0012, 0.0002 | `tests_rubin.csv` [table=step_function, sample=pooled, spec=halves, item=all_equal]: stat; `tests_rubin.csv` [table=step_function, sample=pooled, spec=thirds, item=all_equal]: stat; `tests_rubin.csv` [table=step_function, sample=pooled, spec=quarters, item=all_equal]: stat; `tests_rubin.csv` [table=step_function, sample=pooled, spec=halves, item=all_equal]: p; `tests_rubin.csv` [table=step_function, sample=pooled, spec=thirds, item=all_equal]: p; `tests_rubin.csv` [table=step_function, sample=pooled, spec=quarters, item=all_equal]: p. D1; robust variances (decision 91) |
| 754 | pre-2008 thirds: earliest 0.08 (t = 0.15), most recent 4.01 (t = 2.36); lambda 1.2; all p < 0.05 | 0.384 (t = 0.81) and 2.730 (t = 1.63); p = 0.0003, 0.0080, 0.0016 | `tests_rubin.csv` [table=step_function, sample=pre, spec=thirds, item=segment1]: b, stat; `tests_rubin.csv` [table=step_function, sample=pre, spec=thirds, item=segment3]: b, stat; `tests_rubin.csv` [table=step_function, sample=pre, spec=halves, item=all_equal]: p; `tests_rubin.csv` [table=step_function, sample=pre, spec=thirds, item=all_equal]: p; `tests_rubin.csv` [table=step_function, sample=pre, spec=quarters, item=all_equal]: p |
| 756 | post-2008 thirds 0.38, -1.03, -0.26 (chi2 = 2.25, p = 0.32); halves 6.40 against 2.23, p = 0.007; S = 3, 4 | -0.267, -0.661, 0.162 (F = 1.18, p = 0.310); halves 4.034 against 0.776, p = 0.016; quarters p = 0.034 | `tests_rubin.csv` [table=step_function, sample=post, spec=thirds, item=segment1]: b; `tests_rubin.csv` [table=step_function, sample=post, spec=thirds, item=segment2]: b; `tests_rubin.csv` [table=step_function, sample=post, spec=thirds, item=segment3]: b; `tests_rubin.csv` [table=step_function, sample=post, spec=thirds, item=all_equal]: stat, p; `tests_rubin.csv` [table=step_function, sample=post, spec=halves, item=segment2]: b; `tests_rubin.csv` [table=step_function, sample=post, spec=halves, item=segment1]: b; `tests_rubin.csv` [table=step_function, sample=post, spec=halves, item=all_equal]: p; `tests_rubin.csv` [table=step_function, sample=post, spec=quarters, item=all_equal]: p |
| 758 | "collapse of monotonicity ... independently corroborates the structural break"; lambda about 1.2; three- to seven-fold | **dropped.** too strong for the corrected numbers (`docs/phase1_results.md`, Step 1.1) |  |
| 766-769 | 41-point grids over [0, 2] for the exponential and hyperbolic forms | exponential 0 to 0.2 in steps of 0.005 (41 points); hyperbolic 0 to 2 in steps of 0.05 (41 points) | `config/config.do`: exp_*, hyp_* |
| 803-817 | "within 0.04 and 0.06 per cent", "under 0.01 per cent"; "statistically indistinguishable" | gap to the power form in log points (mean of five implicates): exponential -11.1 pooled, -10.4 before, -1.4 after 2008; hyperbolic -14.5, -11.9, -2.3. The power form is preferred pooled and before 2008; after 2008 the three cannot be told apart | `likelihoods.csv` [forms]: ll_mean5 minus that of the power form. a share of the log-likelihood level has no meaning (plan Step 1.2) |

### 5.10 Bootstrap

| Line | Thesis | Version 1 | Source |
| --- | --- | --- | --- |
| 823 | 200 replications | 1,000 draws, households drawn within each wave (decision 27) | `bootstrap.csv` [sample=pooled, stat=draws]: value |
| 825 | five-implicate optimum about 1.2 pooled (1.0 on implicate 1); 1.2 before 2008 under either rule | pooled 1.1 (1.0 on implicate 1); before 2008 1.2 (1.1) | `lambda_choice.csv` [form=power, outcome=participation, sample=pooled, rule=sum5]: param; `lambda_choice.csv` [form=power, outcome=participation, sample=pooled, rule=imp1]: param; `lambda_choice.csv` [form=power, outcome=participation, sample=pre, rule=sum5]: param; `lambda_choice.csv` [form=power, outcome=participation, sample=pre, rule=imp1]: param |
| 863 | lambda 1.24 ± 0.27 and 1.41 ± 0.34; 95% intervals [1.0, 1.9] and [1.0, 2.2] | median 1.1 (0.7 to 1.5) pooled; 1.2 (0.7 to 1.7) before 2008 | `bootstrap.csv` [sample=pooled, stat=lam_sum5_p50]: value; `bootstrap.csv` [sample=pooled, stat=lam_sum5_p2.5]: value; `bootstrap.csv` [sample=pooled, stat=lam_sum5_p97.5]: value; `bootstrap.csv` [sample=pre, stat=lam_sum5_p50]: value; `bootstrap.csv` [sample=pre, stat=lam_sum5_p2.5]: value; `bootstrap.csv` [sample=pre, stat=lam_sum5_p97.5]: value |
| 863 | bootstrap s.d. of beta 1.74 and 2.22 against 1.69 and 2.20 ("within three per cent") | 1.608 and 2.389 at the fixed lambda, against replicate standard errors of 1.610 and 2.256 | `bootstrap.csv` [sample=pooled, stat=beta_full_sd]: value; `bootstrap.csv` [sample=pre, stat=beta_full_sd]: value; `replicate_se.csv` [spec=participation_pooled]: se_rep; `replicate_se.csv` [spec=participation_pre]: se_rep |
| 865 | of 200 draws: 68 at lambda = 0, 17 in (0, 1], 102 in [2, 3] (mean 2.50, s.d. 0.26), 13 in (1, 2) or (3, 5], 2 between the peaks; 42 per cent, 34.0 per cent, 51 per cent, 7 per cent | of 1,000 draws, 170 choose lambda below 0, 261 from 0 to 1 and 569 above 1 (0 exactly 0); 8.0% sit on the lower edge of the grid; 95% range -1.0 to 2.95; in the full sample, within 1.92 of the best: -1.0 to -0.5; 0.4 to 0.9; 1.4 to 4.9 | `bootstrap_draws.csv` [post]: lam_sum5, counted; `bootstrap.csv` [sample=post, stat=lam_sum5_p2.5]: value; `bootstrap.csv` [sample=post, stat=lam_sum5_p97.5]: value; `lambda_profile.csv` [power, participation, post]: grid points within 1.92 of the best (mean of five implicates) |
| 867 | "post-crisis lambda differs sharply from pre-crisis 1.2 at either candidate optimum"; "not an artefact" | **dropped.** not supported on the corrected data: after 2008 lambda is not pinned down (decision 69) |  |
| 869 | rolling-window estimate for 2013-2019 (2.1); 2010 | **dropped.** Table 5 and Figure 8 are dropped (decision 112) |  |
| 871 | 95% interval -5.70 to 8.83 | -24.58 to 19.77 with lambda searched; 0.21 to 17.10 at the fixed lambda of 2.2 | `bootstrap.csv` [sample=post, stat=beta_chosen_p2.5]: value; `bootstrap.csv` [sample=post, stat=beta_chosen_p97.5]: value; `bootstrap.csv` [sample=post, stat=beta_full_p2.5]: value; `bootstrap.csv` [sample=post, stat=beta_full_p97.5]: value; `lambda_choice.csv` [form=power, outcome=participation, sample=post, rule=sum5]: param |
| 871 | after minus before 2008 (not in the thesis) | -30.52 to 10.62 at one common lambda (85.7% of draws below zero); -35.72 to 10.32 with each period's own lambda (67.4%) | `bootstrap.csv` [sample=post_minus_pre, stat=beta_common_p2.5]: value; `bootstrap.csv` [sample=post_minus_pre, stat=beta_common_p97.5]: value; `bootstrap.csv` [sample=post_minus_pre, stat=beta_common_share_below_0]: value; `bootstrap.csv` [sample=post_minus_pre, stat=beta_chosen_p2.5]: value; `bootstrap.csv` [sample=post_minus_pre, stat=beta_chosen_p97.5]: value; `bootstrap.csv` [sample=post_minus_pre, stat=beta_chosen_share_below_0]: value |

### 6. Discussion

| Line | Thesis | Version 1 | Source |
| --- | --- | --- | --- |
| 883 | lambda 1.0; coefficient 7.991 | 7.735 (1.610), t = 4.80, at lambda 1.1 | `replicate_se.csv` [spec=participation_pooled]: b, se_rep; t = coefficient / standard error; `replicate_se.csv` [spec=participation_pooled]: lambda |
| 883 | marginal effect 1.830; 10th to 90th percentile about 4.4 pp; "roughly 8 pp" | before 2008: marginal effect 2.799 (0.622); p10-p90 gap of the experienced return 3.3 points; standardised effect 9.3 points (2.1), 5.0 to 14.5 with lambda searched | `strength.csv` [panel=standardised, model=split, item=own, stat=ame_pre]: est, se_rep; `strength.csv` [panel=standardised, model=split, item=own, stat=spread_pre]: est; `strength.csv` [panel=standardised, model=split, item=own, stat=delta_pre]: est, se_rep; `strength.csv` [panel=bootstrap, model=split, item=search, stat=delta_pre_p2.5]: est; `strength.csv` [panel=bootstrap, model=split, item=search, stat=delta_pre_p97.5]: est. decision 113 |
| 883 | approximately 1.3 (Malmendier and Nagel) | citation, unchanged | `paper/numbers_literature.tex`, checked against the source |
| 885 | DC/IRA share coefficient 0.369; 401(k); late 1990s; Pension Protection Act of 2006; 1960-2007 | **dropped.** the control is dropped (decision 74); the passage on why the risky-share result fails goes with it |  |
| 885 | "non-replication" of risk tolerance | rewritten: same sign and significant, 2.560 (0.896), at under half the size of their coefficient (decision 117) | `replicate_se.csv` [spec=risk_tolerance_pooled]: b, se_rep |
| 892 | lambda 1.2 before; peaks near 0 and about 2.5 after 2008 | 1.2 before; after 2008, within 1.92 of the best: -1.0 to -0.5; 0.4 to 0.9; 1.4 to 4.9 | `lambda_choice.csv` [form=power, outcome=participation, sample=pre, rule=sum5]: param; `lambda_profile.csv` [power, participation, post]: grid points within 1.92 of the best (mean of five implicates) |
| 898 | LR statistics 127.6 to 162.0; 1998; internet penetration 18 per cent (1997) to 62 per cent (2007); mid-1990s; 2006; Form 477 | **dropped.** Table 4 is dropped (decision 112); plan Step 1.8: say that the effect changed, not why |  |
| 900 | lambda 2.1 after the 2013 cut, and its explanation; 2010s; late 1990s | **dropped.** Table 4 is dropped (decision 112); plan Step 1.8 deletes the explanation |  |
| 907 | 8.06 against 7.87, Wald p = 0.876 | gains 9.826 (3.123), losses 3.980 (4.410); gains minus losses 5.845 (6.642), 95% interval -7.20 to 18.89, p = 0.379 | `tests_rubin.csv` [table=gains_losses, sample=pooled, spec=asymmetric, item=gains]: b, se; `tests_rubin.csv` [table=gains_losses, sample=pooled, spec=asymmetric, item=losses]: b, se; `tests_rubin.csv` [table=gains_losses, sample=pooled, spec=asymmetric, item=gains_minus_losses]: b, se, lo, hi, p |
| 907 | loss-aversion parameter of about 2.25 (Tversky and Kahneman) | citation, unchanged | `paper/numbers_literature.tex`, checked against the source. prospect-theory framing goes (plan Step 1.8) |
| 914 | retirement 6.29 against taxable 3.28 | taxable 2.538 (1.374) at lambda 0.6; retirement 6.165 (1.303) at lambda 1.5; different lambdas, so not comparable as they stand (decision 70) | `replicate_se.csv` [spec=taxable_pooled]: b, se_rep, lambda; `replicate_se.csv` [spec=retirement_pooled]: b, se_rep, lambda |
| 914 | base rates 49.9 against 24.5 per cent | 45.8 against 24.4 per cent | `summary.csv` [table=stats, sample=all, variable=retirement_participation, stat=mean]: value; `summary.csv` [table=stats, sample=all, variable=taxable_participation, stat=mean]: value |
| 916 | internet interaction -0.132 (t = -0.08); footnote 9: 9.6 per cent (1998), 48.6 per cent (2019), -1.88 (t = -0.74), 1.64 (t = 0.58), t = 4.00; 2006 | **dropped.** not re-estimated on the corrected data; dropped with the passages on why the effect changed (decision 113) |  |
| 918 | rolling-window paragraph (1990s and 2000s; rebound in 2013-2019; wealth quartiles) | **dropped.** Table 5 and Figure 8 are dropped (decision 112) |  |
| 925 | limitations: waves of 1960-1983; sample begins in 1989 | citation, unchanged | `paper/numbers_literature.tex`, checked against the source |
| 925 | implicate optima within [1.0, 1.3], 1.0 on implicate 1, about 1.2 on average | best lambda of the five implicates: 1.0 to 1.1; five implicates summed: 1.1; coefficient at the two neighbouring grid points: 7.819 and 7.506 | `lambda_profile.csv` [power, participation, pooled]: best grid point of each implicate; `lambda_choice.csv` [form=power, outcome=participation, sample=pooled, rule=sum5]: param; `lambda_rule.csv` [outcome=participation, sample=pooled, item=below]: b; `lambda_rule.csv` [outcome=participation, sample=pooled, item=above]: b |
| 925 | rho of the estimates -0.92; peaks at lambda = 0 and about 2.5 | **dropped.** decision 113; the post-2008 likelihood has three regions, not two peaks (decision 69) |  |
| 925 | clustered standard error ratio about 1.09 | 1.12 | `replicate_se.csv` [participation_pooled]: se_cluster / se_model |

### 7. Conclusion

| Line | Thesis | Version 1 | Source |
| --- | --- | --- | --- |
| 934 | beta = 7.99, t = 4.73; lambda 1.0 | 7.735 (1.610), t = 4.80, at lambda 1.1 | `replicate_se.csv` [spec=participation_pooled]: b, se_rep; t = coefficient / standard error; `replicate_se.csv` [spec=participation_pooled]: lambda |
| 934 | approximately 1.3 (Malmendier and Nagel) | citation, unchanged | `paper/numbers_literature.tex`, checked against the source |
| 936 | lambda 1.2 before 2008 | 1.2; within 1.92 of the best: 0.9 to 1.5; bootstrap 95% range 0.7 to 1.7 | `lambda_choice.csv` [form=power, outcome=participation, sample=pre, rule=sum5]: param; `lambda_profile.csv` [power, participation, pre]: grid points within 1.92 of the best (mean of five implicates); `bootstrap.csv` [sample=pre, stat=lam_sum5_p2.5]: value; `bootstrap.csv` [sample=pre, stat=lam_sum5_p97.5]: value |
| 936 | 2.5 in 51 per cent of resamples, 0 in 42 per cent | of 1,000 draws, 170 choose lambda below 0, 261 from 0 to 1 and 569 above 1 (0 exactly 0); 8.0% sit on the lower edge of the grid; 95% range -1.0 to 2.95; in the full sample, within 1.92 of the best: -1.0 to -0.5; 0.4 to 0.9; 1.4 to 4.9 | `bootstrap_draws.csv` [post]: lam_sum5, counted; `bootstrap.csv` [sample=post, stat=lam_sum5_p2.5]: value; `bootstrap.csv` [sample=post, stat=lam_sum5_p97.5]: value; `lambda_profile.csv` [power, participation, post]: grid points within 1.92 of the best (mean of five implicates) |
| 936 | bootstrap interval -5.70 to 8.83 | -24.58 to 19.77 with lambda searched; 0.21 to 17.10 at the fixed lambda of 2.2 | `bootstrap.csv` [sample=post, stat=beta_chosen_p2.5]: value; `bootstrap.csv` [sample=post, stat=beta_chosen_p97.5]: value; `bootstrap.csv` [sample=post, stat=beta_full_p2.5]: value; `bootstrap.csv` [sample=post, stat=beta_full_p97.5]: value; `lambda_choice.csv` [form=power, outcome=participation, sample=post, rule=sum5]: param |
| 936 | placebo sentence | **dropped.** Table 4 is dropped (decision 112) |  |
| 938 | gains 8.06, losses 7.87, Wald p = 0.876 | gains 9.826 (3.123), losses 3.980 (4.410); gains minus losses 5.845 (6.642), 95% interval -7.20 to 18.89, p = 0.379 | `tests_rubin.csv` [table=gains_losses, sample=pooled, spec=asymmetric, item=gains]: b, se; `tests_rubin.csv` [table=gains_losses, sample=pooled, spec=asymmetric, item=losses]: b, se; `tests_rubin.csv` [table=gains_losses, sample=pooled, spec=asymmetric, item=gains_minus_losses]: b, se, lo, hi, p |
| 938 | jointly significant, p < 0.0001 | p = 0.0001 | `tests_rubin.csv` [table=gains_losses, sample=pooled, spec=asymmetric, item=joint_zero]: p |
| 940 | retirement 6.29 against taxable 3.28 | taxable 2.538 (1.374) at lambda 0.6; retirement 6.165 (1.303) at lambda 1.5; different lambdas, so not comparable as they stand (decision 70) | `replicate_se.csv` [spec=taxable_pooled]: b, se_rep, lambda; `replicate_se.csv` [spec=retirement_pooled]: b, se_rep, lambda |
| 942 | "the 2022 SCF wave would ... test whether the 2020 COVID-19 crash ..." | corrected: 2020 is a positive year in annual data; 2022 is the down year and enters only the 2025 wave (plan Step 1.8) |  |
