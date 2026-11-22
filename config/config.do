* Every parameter of the project, in one place.
* Stata reads this file directly. Python reads the same file through code/lib/config.py.
* The switches below are the corrected settings (Phase 1; one fix per commit, docs/bridge_table.md).
* The May 2026 thesis, errors included, is profile_thesis further down (docs/thesis_audit_2026-11-19.md).

global waves            "1989 1992 1995 1998 2001 2004 2007 2010 2013 2016 2019"
global extract_vintage  "extract_2025usd"
global educ_coding      "corrected"
global deflation        "single"
global risk_scale       "corrected"
global retirement_equity "reteq"
global return_timing    "calendar"

global age_min      25
global age_max      75

global lambda_min   0
global lambda_step  0.1
global lambda_n     51

* First wave of the "post-2008" subsample; earlier waves are "pre-2008".
global post_start   2010

* Lambda values of the thesis (May 2026: grid search on implicate 1, grid 0 to 5). Scripts pick the
* experienced-return column by these values (lambda_index), never by its position on the grid.
global thesis_lambda_pooled  1.0
global thesis_lambda_pre     1.2
global thesis_lambda_post    0.0
global thesis_lambda_share   0.0
global thesis_lambda_risk    1.5
global thesis_lambda_account 1.0

global base_seed    20261121

* Holdout (plan Step 0.8 and Phase 4). While holdout_open is 0, only the whitelist of these waves is built
* (identifiers, weights, age, education, race, marital status, children); every other variable stays
* unread until Phase 4 sets holdout_open to 1.
global holdout_open     0
global holdout_waves    "2022 2025"
global holdout_vintage  "extract_2025usd"
global holdout_whitelist "yy1 y1 wgt age educ edcl race married kids"

* Profiles: named sets of the switches above, applied by use_profile (code/lib/profiles.do). A profile is
* built into data/derived/profiles/<name>/, so it never overwrites the main build in data/derived/.
* profile_thesis is the May 2026 thesis, errors included. tests/stata/test_gate0.do rebuilds it at the end
* of every run of run_all.do and checks thesis Tables 2 and 3 (Gate 0); set check_gate0 to 0 to skip it.
global profile_switches "extract_vintage educ_coding deflation risk_scale retirement_equity return_timing"
global profile_thesis    "extract_vintage=extract_2022usd educ_coding=thesis    deflation=thesis risk_scale=thesis    retirement_equity=thesis return_timing=thesis"
global check_gate0      1

* Bridge from the thesis to the corrected specification (decision 37; docs/bridge_table.md). Each step
* changes exactly one switch of the step before it (tests/test_config.py checks this). bridge_steps is the
* order of the rows; bridge_run lists the steps that "do run_all.do bridge" rebuilds and re-estimates
* (all of them unless only some need a rerun).
global bridge_steps "thesis educ deflation risk reteq timing vintage"
global profile_educ      "extract_vintage=extract_2022usd educ_coding=corrected deflation=thesis risk_scale=thesis    retirement_equity=thesis return_timing=thesis"
global profile_deflation "extract_vintage=extract_2022usd educ_coding=corrected deflation=single risk_scale=thesis    retirement_equity=thesis return_timing=thesis"
global profile_risk      "extract_vintage=extract_2022usd educ_coding=corrected deflation=single risk_scale=corrected retirement_equity=thesis return_timing=thesis"
global profile_reteq     "extract_vintage=extract_2022usd educ_coding=corrected deflation=single risk_scale=corrected retirement_equity=reteq  return_timing=thesis"
global profile_timing    "extract_vintage=extract_2022usd educ_coding=corrected deflation=single risk_scale=corrected retirement_equity=reteq  return_timing=calendar"
global profile_vintage   "extract_vintage=extract_2025usd educ_coding=corrected deflation=single risk_scale=corrected retirement_equity=reteq  return_timing=calendar"
global bridge_run   "thesis educ deflation risk reteq timing vintage"

* Allowed values
*   extract_vintage    extract_2022usd (thesis) | extract_2025usd
*   educ_coding        thesis (educ==12/13/14)  | corrected (edcl)
*   deflation          thesis (extract dollars deflated a second time) | single
*   risk_scale         thesis (X3014 as asked: 1 substantial risk ... 4 no risk) | corrected (reversed: 4 = most tolerant)
*   retirement_equity  thesis (total equity minus stocks minus X3822) | reteq (the Fed's RETEQ; taxable = STOCKS + STMUTF)
*   return_timing      thesis (histories end in January of the year before the survey) | calendar
