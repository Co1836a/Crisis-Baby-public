# Crisis Babies: working notes

The project README until 6 December 2026, when `README.md` became the replication README of the coding sample
(decision 124). Kept as the working notes: status, the steps one by one, layout and rules. Paths are relative to
the repository root.

Has the link between lived stock-market returns and stock-market participation changed
since the 2000s, and why? Survey of Consumer Finances, 1989-2025. The project starts
from an undergraduate thesis (May 2026) that replicated and extended Malmendier and
Nagel (2011), and rebuilds it into a paper and a replication package.

Status (6 December 2026): writing-sample version 1 is drafted (decisions 112 and 116 in `docs/decision_log.md`): `paper/main.tex` with its sections in `paper/sections/`, every number a macro written by `code/03_output`; the read-through for contradictions is done (decisions 117, 118) and the tag `ws-v1` waits for H. Chen's reading of the PDF. The map from the thesis to its replacement is `docs/exhibit_map.md`. Steps 1.1 to 1.7 of Phase 1 are done (`docs/phase1_results.md`), and Steps 2.1 and 2.2 of Phase 2 were run ahead of Gate 1 (`docs/phase2_results.md`). Phase 0 is closed and Gate 0 is met. The five fixes found in
the audit and the switch to the 2025-dollar extracts are in place, one commit each; `docs/bridge_table.md` shows
what each one does to the thesis numbers. `config/config.do` now holds the corrected settings; the thesis
settings are `profile_thesis`, rebuilt and checked against thesis Tables 2 and 3 at the end of every run.
The 2022 and 2025 waves are built from a whitelist only and the rest is sealed until Phase 4.
The main specification controls for eligibility for an employer plan (`pension_control` in `config/config.do`);
the thesis control is a robustness row. Main standard errors use the Fed's replicate weights (Step 1.4).
Next: the text of version 1 (plan Step 1.8), then the coding sample; the identification work of decision 111 after both.

## How to run

**Everything in one command:** `python run_pipeline.py` (or double-click `run_pipeline.bat`). It runs, in order: the
Stata build and tests with the bridge steps, `pytest`, the lambda searches, the replicate loops, the bootstrap, the
Stata tables, the Python twins (`python`, `compare`, `table`; a comparison that does not print MATCH stops the run),
the bridge table, the paper's numbers, tables and figures, and `pdflatex` on `paper/main.tex`. Several hours on a
first run; replicate fits and bootstrap draws of an unchanged specification are skipped on the next. `--list` prints
the commands without running them, `--from <stage>`, `--only <stage> ...` and `--skip <stage> ...` choose stages,
`--scripts <name> ...` restricts the table stages to some scripts. It stops at the first failure and says how to go
on; `output/logs/pipeline.log` records each command and its time. The paragraphs below describe the same steps one
by one.

Double-click `run_stata.bat` (runs Stata in the background, no window), or in Stata (StataNow 19.5): `cd` to
this folder, then `do run_all.do`. About two minutes. The log is `output/logs/run_all.log`.
`run_all.do` builds the data under the settings in `config/config.do` (into `data/derived/`) and then runs
the tests. One of them is Gate 0: it rebuilds the data under the thesis settings (`profile_thesis`, into
`data/derived/profiles/thesis/`) and checks that thesis Tables 2 and 3 still come out to three decimals
(`output/tables/gate0_comparison.csv`). So the thesis can always be reproduced, whatever the main settings are.
`run_stata_bridge.bat` (`do run_all.do bridge`) does the same and then rebuilds the bridge table: seven
profiles from the thesis to the corrected settings, 16 minutes. Afterwards, in Python:
`python code/02_analysis/03_bridge_table.py lambda <steps>` and `... table`.
`run_stata_tables.bat` (`do run_all.do tables`) does the build and the tests and then the Phase 1 tables
(`code/02_analysis/1x_*.do`, about 30 minutes; log `output/logs/run_tables.log`). Each table has a Python twin
(`python code/02_analysis/1x_<name>.py python | compare | table`) that recomputes it, compares the two and
writes the Markdown table. The lambda each table uses comes from the grid search
`python code/02_analysis/10_lambda_search.py [outcome]`, which must be run after the build and before the
tables whenever the grid, a switch or the specification changes. Its outcomes: `participation`, `taxable`,
`retirement`, `part_thesis`, `part_offered`, `part_none` (the participation probit under the other pension
controls), `risky_share`, `share_all`, `risk_tolerance`. One or two per call; `risk_tolerance` alone.
Step 1.4 has two long Python jobs. The replicate fits: `python code/02_analysis/17_replicate_se.py replicates
[spec ...] --jobs 2` (999 fits per coefficient, about a minute each; the ordered probit in two parts with
`--reps 1-400` and `--reps 401-999`). The bootstrap: double-click `run_bootstrap.bat` (1,000 draws with the
lambda search redone in each; about two and a half hours on 12 processes, `boot_jobs` in `config/config.do`;
it can be stopped and started again). Then `run_stata_step14.bat` (`do run_all.do only 17_replicate_se
18_bootstrap`: the two Step 1.4 tables on the data as built, two minutes) and the Python `python`, `compare`
and `table` modes.
Phase 2 (Steps 2.1 and 2.2), after the Phase 1 searches: `python code/02_analysis/19_age_profiles.py search` (the
lambda pair of each two-period model), `python code/02_analysis/19_age_profiles.py replicates --jobs 2` and
`python code/02_analysis/20_strength.py replicates --jobs 2` (replicate fits, about 25 minutes on two cores; they
can be stopped and started again), `python code/02_analysis/20_strength.py grid`, then `run_stata_phase2.bat`
(`do run_all.do only 19_age_profiles 20_strength`, a few minutes; `run_stata_tables.bat` runs them too) and the
`python`, `compare` and `table` modes of the two scripts.
Summary statistics (thesis Table 1 and the series behind Figures 1, 2 and 7): `run_stata_summary.bat`
(`do run_all.do only 21_summary`, under a minute; `run_stata_tables.bat` runs it too), then
`python code/02_analysis/21_summary.py python | compare | table`.
The paper's inputs, once every table above is there: `python code/03_output/paper_numbers.py` (every number of the
text as a LaTeX macro, `paper/numbers.tex`), `python code/03_output/paper_tables.py` (`paper/tables/*.tex`) and
`python code/03_output/paper_figures.py` (`paper/figures/*.pdf`). They estimate nothing: each value is looked up
in `output/tables`. `python code/03_output/exhibit_map.py check` rewrites `docs/exhibit_map.md`.
Stata builds the data and the main tables; Python (`code/00_audit`, later `code/02_analysis`) does the
grid searches, bootstraps and simulations and reads the same `config/config.do`.

## Layout

| Folder | Contents | In git? |
| --- | --- | --- |
| `config/` | `config.do`: every parameter (lambda grid, sample years, seeds, draws, switches, profiles, `holdout_open`). `thesis_targets.csv`: the thesis numbers that the first bridge row must match | yes |
| `code/00_audit/` | Checks on the thesis numbers (Python, no Stata needed) | yes |
| `code/01_build/` | Clean the SCF, build experienced returns and exposure measures | yes |
| `code/02_analysis/` | Estimation, tests, bootstrap, simulation. `0x`: Gate 0 and the bridge; `10`: grid searches; `11`-`13`: plan Steps 1.1 to 1.3; `14`: Step 1.5 (pension control); `15`: Step 1.6 (risky share, risk tolerance); `16`: Step 1.7 (probit scale); `17`, `18`: Step 1.4 (replicate-weight standard errors, bootstrap); `19`: Step 2.1 (age profiles); `20`: Step 2.2 (strength at a fixed lambda); `21`: summary statistics and the series behind the descriptive figures; each as a Stata script and its Python twin | yes |
| `code/03_output/` | Formats what `output/tables` holds, and estimates nothing: `paper_numbers.py`, `paper_tables.py`, `paper_figures.py`, the look-ups they share (`lookup.py`) and the map from the thesis to its replacement (`exhibit_map.py`) | yes |
| `code/lib/` | Reusable functions, Stata (`rubin.do`, `lambda.do`, `profiles.do`, `holdout.do`, `estimate.do`) and Python (probit, other estimators in `models.py`, grid search, bootstrap, replicate weights, the two-period model in `twoperiod.py`, Rubin, config, per-implicate fits, Stata-Python comparison) | yes |
| `tests/` | Known-truth tests: `python -m pytest tests`; the Stata seal test runs inside `run_all.do` | yes |
| `data/raw/` | Downloads, never edited. See `data/README.md` | no |
| `data/derived/` | Built by code only. `profiles/<name>/` holds the same build under a named profile (the thesis settings, the bridge steps) | no |
| `data/sealed/` | 2022 and 2025 outcome and asset variables. Empty until Phase 4: built only when `holdout_open` is 1 | no |
| `output/` | `tables/`, `figures/`, `numbers/`, `logs/`, all written by code | yes |
| `paper/` | Paper source: `main.tex` and `sections/` (version 1; compile with `pdflatex main` twice, from `paper/`). `numbers.tex`, `numbers_literature.tex`, `tables/` and `figures/` are written by `code/03_output` and never edited by hand; `Initial Latex/` is the thesis source as submitted | yes |
| `docs/` | Plan, thesis, audit, decision log, holdout disclosure log | yes |
| `archive/thesis_2026-05/` | The thesis code, logs and data exactly as they were. Read-only | code and logs only |

## Rules

1. Raw data is never edited. Everything in `data/derived/` and `output/` can be deleted and rebuilt.
2. All paths are relative to this folder.
3. Nothing runs from `archive/`. It is the record of what produced the thesis.
4. The 2022 and 2025 participation data stay sealed until Phase 4 (`docs/holdout_disclosure_log.md`).

## Run times and computing budget

`run_all.do`: about one minute in StataNow 19.5 SE (54 seconds on 21 Nov 2026). Python tests (`python -m pytest tests`): about 20 seconds.
The heavy jobs of the plan, costed in Step 0.3 (`output/tables/computing_budget.csv`, details in
`docs/phase0_checks.md`): about 28 core-hours in all, 14 hours on two cores. A Stata SE probit takes 1.4 s;
the Python probit 0.13 s cold and 0.06 to 0.085 s warm, so every loop of fits runs in Python.

Python 3.10; packages and versions in `requirements.txt` (numpy, pandas, scipy; pytest and statsmodels for the tests; matplotlib for the figures).

## Data and software

To be completed at Gate 0, following the Social Science Data Editors README template:
data sources and download instructions, software versions, run times, and which script
makes each table and figure.
