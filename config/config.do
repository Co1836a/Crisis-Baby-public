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

* Pension control of every regression (plan Step 1.5). Not a build switch: the build makes every variable
* below, and the regressions choose (pension_controls in code/lib/estimate.do, PENSION_CONTROLS in
* code/lib/analysis_data.py). Defined-benefit coverage (has_db_pension) is a control under every value.
*   thesis       has_dc_pension: holds an account-type plan (THRIFT > 0). Partly the outcome itself: most
*                such accounts hold equity. The thesis control; kept as a robustness row. The thesis
*                regressions for the risky share and risk tolerance also had pct_liq_in_dc
*   eligibility  plan_eligible: head or spouse is in a plan on the current job, or is eligible for the
*                employer's plan (X4135, X4137, X4735, X4737 = 1). Set by the employer, not by the household
*   offered      plan_offered: the employer offers a plan, whether or not the person is eligible yet
*                (X4135, X4136, X4735, X4736 = 1)
*   none         no account-plan control
* Gate 0 and the bridge table keep the thesis control whatever this says.
global pension_control  "eligibility"

global age_min      25
global age_max      75

* Lambda grid: lambda_min + j*lambda_step, j = 0, ..., lambda_n-1. Since Step 1.3 it runs from -1 to 5 (the
* thesis grid was 0 to 5: lambda_min 0, lambda_n 51). Negative lambda puts more weight on early-life years.
global lambda_min   -1
global lambda_step  0.1
global lambda_n     61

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

* Which lambda the tables use (plan Step 1.3; lambda_choice in code/lib/lambda.do, code/lib/lambda_rule.py).
*   thesis  the thesis lambdas above, as in the bridge table
*   sum5    for each outcome and sample, the grid point with the highest log-likelihood summed over the
*           five implicates (output/tables/lambda_choice.csv, written by code/02_analysis/10_lambda_search.py)
global lambda_rule  "sum5"

* Step 2.2: besides the lambda the pooled sample chooses, the test of equal strength before and after 2008 is
* repeated at these fixed lambdas, the same in both periods (the plan's 0, 1 and 2.5: equal weights, the
* linear weights of the thesis, and the post-2008 peak of the thesis bootstrap).
global fixed_lambdas "0 1 2.5"

* Grids for the two alternative weighting forms of thesis Table 10: exponential exp(-rho k) and hyperbolic
* 1/(1 + h k), k = years before the survey; <form>_min + j*<form>_step, j = 0, ..., <form>_n-1.
* The thesis searched both on 0 to 2 in steps of 0.05. For the exponential form that grid is almost all
* unusable: from rho = 0.2 on, less than 0.002% of the variance of A is left within a survey wave (with heads
* aged 25 or more, nearly all the weight is on the same few recent years for everyone), so the year effects
* absorb it. Its grid is therefore 0 to 0.2 in steps of 0.005 (docs/phase1_results.md, Step 1.2).
global exp_min   0
global exp_step  0.005
global exp_n     41
global hyp_min   0
global hyp_step  0.05
global hyp_n     41

* Step function of thesis Table 9: the history is cut into this many equal pieces (one specification each).
global segment_specs "2 3 4"

global base_seed    20261121

* Descriptive exhibits (code/02_analysis/21_summary.do: thesis Table 1 and the series behind Figures 1, 2, 7).
* "Old" heads are older than old_above and "young" heads are young_upto or younger, as in Figure I of
* Malmendier and Nagel. crisis_year: the calendar year whose real stock return the introduction quotes.
global old_above    60
global young_upto   40
global crisis_year  2008

* Step 1.4. Replicate weights: the Fed's 999 bootstrap replicate weights (data/raw/scf/replicate_weights/), used
* on implicate 1 (code/lib/replicate.py). rep_check: how many of the replicate fits of each spec Stata redoes, as
* its check of the Python loop (17_replicate_se.do).
global rep_check    3
* Worker processes of the replicate loops (17_replicate_se.py, 19_age_profiles.py, 20_strength.py) when
* run_pipeline.py starts them; --jobs on the command line overrides it. Any number gives the same results.
global rep_jobs     2
* Bootstrap that redoes the lambda search in every draw (18_bootstrap.py, run_bootstrap.bat): number of draws,
* draws per chunk file (a stopped run loses at most the chunks in progress), worker processes (at most the
* number of processor cores). Draw d uses the seed base_seed + d.
global boot_draws   1000
global boot_chunk   20
global boot_jobs    12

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
