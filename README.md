# Replication package: Depression Babies After the Great Recession

*Experience Effects in the Survey of Consumer Finances, 1989-2019.* Hanbing Chen.

This README follows the template of the Social Science Data Editors
(<https://social-science-data-editors.github.io/template_README/>). The notes kept while the project was built,
with the history of every decision, are in `docs/working_notes.md` and `docs/decision_log.md`.

## Overview

The code builds the analysis data from the public files of the Survey of Consumer Finances (SCF) and Robert
Shiller's stock-market series, estimates every number, table and figure of the paper, and compiles the paper.
Stata builds the data and writes the tables; Python runs the long loops (the grid searches over the weighting
parameter lambda, the replicate-weight fits, the bootstrap) and recomputes every Stata table independently as a
check. One command runs everything in order: `python run_pipeline.py` (on Windows, double-click
`run_pipeline.bat`). A first run takes about five hours on a laptop with twelve processes, most of it the
bootstrap; a run in which the loops have already been done takes about 80 minutes.

The package also rebuilds the undergraduate thesis from which the paper started, exactly, and traces each
correction from the thesis to the paper (Appendix A of the paper). That part needs data files that the Federal
Reserve no longer serves; see below. The paper's main results do not need them.

## Data Availability and Provenance Statements

### Statement about rights

- [x] I certify that the author of the manuscript has legitimate access to and permission to use the data used in
  this manuscript.
- [ ] I certify that the author of the manuscript has documented permission to redistribute/publish the data
  contained within this replication package.

The second box is not ticked. The package redistributes no SCF data. It does keep, in
`archive/thesis_2026-05/data_shiller_manual/`, three spreadsheets of the thesis built by hand from Shiller's freely
posted series; no written permission to redistribute them is documented.

### License for data

The data are not redistributed in this package: `data/raw/` and `data/derived/` are excluded from version control.
The SCF public data are published free of charge by the Board of Governors of the Federal Reserve System; its
survey page gives a citation (below) and links to the Board's website policies. Shiller's data are published free
of charge on his website.

### Summary of availability

- [ ] All data **are** publicly available.
- [x] Some data **cannot be made** publicly available.
- [ ] **No data can be made** publicly available.

Every file used for the paper's results is publicly available. The exception is the 2022-dollar vintage of the SCF
summary extract, used only to rebuild the thesis (Gate 0) and the first six steps of the bridge from the thesis to
the paper (Appendix Tables A1 to A3): since its release of 9 October 2026 the Federal Reserve serves every extract
in 2025 dollars only, and the old vintage is no longer available from it. The tables built from it are part of the
package (`output/tables/bridge_table.csv`, `gate0_comparison.csv`), so the appendix can be compiled without it.

### Details on each data source

| Data | Files, as the code expects them | Source | Used for | Provided |
| --- | --- | --- | --- | --- |
| SCF Summary Extract Public Data, 2025 dollars | `data/raw/scf/extract_2025usd/rscfpYYYY.dta`, YYYY = 1989, 1992, ..., 2025 (13 files, 431 MB) | Federal Reserve, Stata extract of each survey; downloaded 20 Nov 2026 | Every estimate of the paper (1989-2019). 2022 and 2025: a whitelist of age, education, race, marital status, children, identifiers and weights only (see *Held-back waves*) | No |
| SCF Summary Extract Public Data, 2022 dollars | `data/raw/scf/extract_2022usd/rscfpYYYY.dta`, 1989-2019 (11 files, 372 MB) | Federal Reserve, downloaded for the thesis (late 2025 and January 2026); no longer served | The thesis rebuild (Gate 0) and bridge steps 0 to 5 only | No |
| SCF Full Public Data Set | `data/raw/scf/full/pYYi6.dta`, 1989-2025 (3.1 GB) | Federal Reserve, Stata full public data set of each survey | Risk tolerance (X3014), stock mutual funds (X3822), employer-plan questions (X4135-X4138, X4735-X4738) | No |
| SCF Replicate Weight Files | `data/raw/scf/replicate_weights/pYY_rw1.dta`; 2001: `scf2001rw1s.dta` (13 files, 544 MB) | Federal Reserve, Stata replicate weights of each survey; downloaded 21 Nov 2026 | The main standard errors (999 replicate weights) | No |
| Shiller, U.S. stock markets 1871-present | `data/raw/shiller/Shiller.xls` (the file `ie_data.xls`, renamed) | <http://www.econ.yale.edu/~shiller/data.htm>; downloaded 30 Jan 2026 | Annual real total returns on the S&P Composite, from the January real total return price (column J) | No |

SCF pages: the current survey at <https://www.federalreserve.gov/econres/scfindex.htm>, earlier surveys at
`https://www.federalreserve.gov/econres/scf_YEAR.htm` (linked from "Previous Surveys"). Unzip each Stata file into
the folder above. Variable names may come in upper or lower case, and the 1989 files may name the identifiers
`X1` and `XX1` in place of `Y1` and `YY1`; the code accepts every one of these spellings (`scf_use` in
`code/lib/scf.do` reads the full public files). `data/README.md` describes each folder in more detail.

Shiller revises his file from time to time (the most recent months and the CPI). A file downloaded later than
30 January 2026 can therefore give slightly different returns for the last years of the sample.

**Held-back waves.** The 2022 and 2025 waves are held back for an out-of-sample test. While `holdout_open` in
`config/config.do` is 0, as it is for the paper, the build reads only the whitelist of `holdout_whitelist` from
these two waves and builds nothing that reveals stock ownership; tests in Stata and Python check this.

## Dataset list

| Data file | Source | Notes | Provided |
| --- | --- | --- | --- |
| `data/raw/...` | see above | downloads, never edited | No |
| `data/derived/*.dta` | all built by `code/01_build` and `code/02_analysis` | about 1.3 GB, rebuilt by the code | No |
| `output/tables/*.csv`, `*.md` | written by `code/02_analysis` | every estimate, with the Python twin of each table (`*_python.csv`) | Yes |
| `config/thesis_targets.csv` | the thesis as printed | the numbers the thesis rebuild must reproduce | Yes |
| `config/literature.csv` | Malmendier and Nagel (2011) and others | the numbers the paper quotes from other papers, with the table each comes from | Yes |

## Computational requirements

### Software requirements

- **Stata**: StataNow 19.5 SE (used for the package). Only official Stata commands are used (`probit`, `oprobit`,
  `fracreg`, `hetprobit`, `regress`); no user-written packages are needed. The path of the Stata program is set
  in `run_stata.bat` (Windows) or in the environment variable `STATA_EXE` (other systems).
- **Python** 3.10 or later (used: 3.13 on Windows for the full run, 3.10 on Linux for the tests). Packages, with the
  versions used, in `requirements.txt`: numpy 2.2.6, pandas 2.3.3, scipy 1.15.3, statsmodels 0.15.0, pytest 9.2.0,
  matplotlib 3.10.9. Install with `python -m pip install -r requirements.txt`. `run_pipeline.py` checks that each
  of them can be imported before it starts.
- **LaTeX**: pdfLaTeX with natbib, booktabs, threeparttable, adjustbox, tabularx, multirow, mathpazo, setspace,
  geometry, caption, enumitem, titlesec, xcolor and hyperref (MiKTeX 26.5 on Windows and TeX Live 2022 on Linux were used). MiKTeX
  installs missing packages on the first compile.

### Controlled randomness

- [x] Random seed is set at `base_seed` in `config/config.do` (line 76). Bootstrap draw d uses the seed
  `base_seed + d` (`code/lib/bootstrap.py`), so the results do not depend on the number of processes or on the
  order in which draws are run.
- [ ] No pseudo random generator is used in the analysis described here.

The replicate weights are the Federal Reserve's and involve no random draws. The tests in `tests/` that simulate
data set their own seeds.

### Memory, runtime, storage requirements

Approximate time needed to reproduce the analyses on a standard (2025) desktop machine:

- [ ] <10 minutes
- [ ] 10-60 minutes
- [ ] 1-2 hours
- [x] 2-8 hours (a first run; about 80 minutes when the replicate fits and bootstrap draws are already done)
- [ ] 8-24 hours
- [ ] 24-48 hours

Storage: about 4.4 GB for the raw files and 1.3 GB for the derived files.

| Stage | Time, last full run | Note |
| --- | --- | --- |
| build (Stata, with the thesis rebuild and the seven bridge steps) | 16 minutes | |
| tests (pytest) | 1 minute | |
| search (lambda grid searches) | 13 minutes | |
| replicates (replicate-weight fits) | under an hour on two processes | skipped if already done |
| bootstrap (1,000 draws, lambda searched in each) | about 2.5 hours on twelve processes | skipped if already done |
| tables (Stata) | 39 minutes | |
| compare (Python twins) | 4 minutes | |
| bridge | 9 minutes | |
| output and paper | 1 minute | |

The package was last run in full on 6 December 2026 on a Windows laptop with an Intel Core Ultra 9 285H processor
and **[RAM: to fill]** of memory. Finished replicate fits and bootstrap draws are filed under a tag of the
specification (`spec_tag` in `code/lib/config.py`), so they are never mixed with results of another specification.

## Description of programs and code

| Folder or file | What it does |
| --- | --- |
| `run_pipeline.py`, `run_pipeline.bat` | Runs every stage in order (below). `--list` prints the commands; `--from`, `--only`, `--skip` and `--scripts` choose stages or scripts. Stops at the first failure and says where to go on. |
| `run_all.do`, `run_stata*.bat` | The Stata entry point: build, Stata tests, the bridge, the tables (`do run_all.do`, `... bridge`, `... tables`, `... only <scripts>`). |
| `config/config.do` | Every parameter: waves, ages, lambda grid, lambda rule, seeds, number of draws and processes, the switches that distinguish the thesis from the paper (`profile_thesis`), the held-back waves. Python reads the same file (`code/lib/config.py`). |
| `code/01_build/` | `01_returns.do`: annual real returns from Shiller's file (row y = calendar year y). `02_clean_scf.do`: the household file. `03_experience.do`: experienced returns on the lambda grid, the step function and the other weighting forms. `04_holdout_waves.do`: the whitelist of 2022 and 2025. |
| `code/02_analysis/` | One Stata script and one Python twin per analysis, numbered as in the table below; the Python twin recomputes the Stata table (`python`), compares the two (`compare`, must print MATCH) and writes the Markdown table (`table`). `01` and `02`/`03`: the thesis rebuild and the bridge. `10_lambda_search.py`: the grid searches. `17`, `18`, `19`, `20` have long loops in Python (`replicates`, `run`, `grid`). |
| `code/03_output/` | Writes the paper's inputs from `output/tables` and estimates nothing: `paper_numbers.py` (every number of the text as a LaTeX macro in `paper/numbers.tex`, and `paper/numbers_literature.tex`), `paper_tables.py` (`paper/tables/`), `paper_figures.py` (`paper/figures/`), `exhibit_map.py` (`docs/exhibit_map.md`, the map from each thesis number to the paper). |
| `code/lib/` | Shared functions in Stata and Python: experienced returns, probit and the other estimators, Rubin's rules, replicate weights, bootstrap, the two-period model. |
| `tests/` | Known-truth tests (`python -m pytest`), and Stata tests run by `run_all.do`: lambda by value, Rubin's rules, the thesis rebuild (Gate 0), the seal on the held-back waves. |
| `paper/` | `main.tex` and `sections/`. No number of the results is typed: all come from `numbers.tex`. `Initial Latex/` is the thesis source as submitted. |
| `coding_sample/` | A self-contained excerpt of the estimation (experienced returns, the lambda search, Rubin's rules, replicate standard errors) with an example on simulated data that needs no SCF files; see its README. |
| `archive/thesis_2026-05/` | The thesis code and logs as they were. Nothing runs from here. |

### License for code

The code is released under the MIT License (`LICENSE`). The text of the paper (`paper/main.tex`,
`paper/sections/`, `paper/main.pdf`) and its figures (`paper/figures/`) are (c) 2026 Hanbing Chen, all rights
reserved; the MIT License does not cover them.

## Instructions to replicators

1. Download the data files listed above into `data/raw/` with the folder and file names given. Without the
   2022-dollar extracts, set `check_gate0` to 0 in `config/config.do` and skip the bridge
   (`python run_pipeline.py --skip bridge`); the appendix tables are then compiled from the files provided.
2. Install Stata, Python with `python -m pip install -r requirements.txt`, and a LaTeX distribution.
3. Set the path of the Stata program in `run_stata.bat` (Windows) or in `STATA_EXE`.
4. From this folder run `python run_pipeline.py` (or double-click `run_pipeline.bat`). Do not edit
   `config/config.do` while it runs.
5. The paper is `paper/main.pdf`. Each table of `output/tables` has been compared between Stata and Python;
   `output/logs/pipeline.log` lists every command with its time.

The stages, in order: build, tests, search, replicates, bootstrap, tables, compare, bridge, output, paper. A run
that stopped can go on from a stage: `python run_pipeline.py --from <stage>`.

## List of tables and programs

The LaTeX of each exhibit is written by the function of the same name in `code/03_output/paper_tables.py` or
`paper_figures.py`, from the files of `output/tables` listed; those files are written by the scripts named (Stata
`.do` and Python twin `.py` in `code/02_analysis/`, unless stated).

| Exhibit | Label (`paper/tables/`, `paper/figures/`) | Output files | Written by |
| --- | --- | --- | --- |
| Table 1 | `summary` | `summary.csv` | `21_summary` |
| Table 2 | `main` | `replicate_se.csv`, `risky_share.csv`, `pension_control.csv`, `lambda_profile.csv` | `17_replicate_se`, `15_risky_share`, `14_pension_control`, `10_lambda_search.py` |
| Table 3 | `periods` | `replicate_se.csv`, `bootstrap.csv`, `pension_control.csv`, `lambda_profile.csv` | `17`, `18_bootstrap`, `14`, `10` |
| Table 4 | `bootstrap` | `bootstrap.csv`, `replicate_se.csv` | `18_bootstrap`, `17` |
| Table 5 | `age_profiles` | `age_profiles.csv` | `19_age_profiles` |
| Table 6 | `strength` | `strength.csv` | `20_strength` |
| Table 7 | `standardised_effect` | `strength.csv` | `20_strength` |
| Table 8 | `gains_losses` | `tests_rubin.csv`, `replicate_se.csv` | `11_tests`, `17` |
| Table 9 | `accounts` | `replicate_se.csv`, `lambda_rule.csv`, `lambda_profile.csv` | `17`, `13_lambda_rule`, `10` |
| Table 10 | `step_function` | `tests_rubin.csv` | `11_tests` |
| Table 11 | `forms` | `likelihoods.csv`, `lambda_choice.csv` | `12_likelihoods`, `10` |
| Table A1 | `bridge` | `bridge_table.csv`, `pension_control.csv`, `replicate_se.csv`, `config/thesis_targets.csv` | `02_bridge.do` and `03_bridge_table.py`, `14`, `17` |
| Table A2 | `bridge_other` | `bridge_table.csv` | `02_bridge.do`, `03_bridge_table.py` |
| Table A3 | `bridge_descriptive` | `summary.csv`, `config/thesis_targets.csv` | `21_summary` |
| Table A4 | `pension_control` | `pension_control.csv` | `14_pension_control` |
| Table A5 | `standard_errors` | `replicate_se.csv` | `17_replicate_se` |
| Table A6 | `probit_scale` | `probit_scale.csv` | `16_probit_scale` |
| Table A7 | `controls` | `probit_scale.csv` | `16_probit_scale` |
| Figure 1 | `old_young` | `summary.csv` | `21_summary` |
| Figure 2 | `experience_by_wave` | `summary.csv` | `21_summary` |
| Figure 3 | `loglik_pooled` | `lambda_profile.csv`, `lambda_choice.csv` | `10_lambda_search.py` |
| Figure 4 | `beta_outcomes` | `lambda_profile.csv`, `lambda_choice.csv` | `10_lambda_search.py` |
| Figure 5 | `loglik_periods` | `lambda_profile.csv`, `lambda_choice.csv` | `10_lambda_search.py` |
| Figure 6 | `beta_periods` | `lambda_profile.csv`, `lambda_choice.csv` | `10_lambda_search.py` |
| Figure 7 | `old_young_periods` | `summary.csv` | `21_summary` |
| Figure A1 | `loglik_risky_share` | `lambda_profile.csv`, `lambda_choice.csv` | `10_lambda_search.py` |
| Figure A2 | `loglik_risk_tolerance` | `lambda_profile.csv`, `lambda_choice.csv` | `10_lambda_search.py` |
| Numbers in the text | `paper/numbers.tex` | all of the above | `paper_numbers.py`; each macro names its source file and row |

## References

Board of Governors of the Federal Reserve System. *Survey of Consumer Finances*, waves 1989 to 2025: Summary Extract
Public Data, Full Public Data Sets and Replicate Weight Files. <https://www.federalreserve.gov/econres/scfindex.htm>.
Accessed 20-21 November 2026 (2025-dollar extracts, replicate weights) and late 2025 to January 2026 (thesis files).

Shiller, Robert J. *U.S. Stock Markets 1871-Present and CAPE Ratio* (`ie_data.xls`). Online data,
<http://www.econ.yale.edu/~shiller/data.htm>. Accessed 30 January 2026.

Li, K. H., T. E. Raghunathan and D. B. Rubin (1991). Large-sample significance levels from multiply imputed data
using moment-based statistics and an F reference distribution. *Journal of the American Statistical Association*
86(416), 1065-1073.

Malmendier, Ulrike, and Stefan Nagel (2011). Depression babies: Do macroeconomic experiences affect risk taking?
*Quarterly Journal of Economics* 126(1), 373-416. <https://doi.org/10.1093/qje/qjq004>

Rubin, Donald B. (1987). *Multiple Imputation for Nonresponse in Surveys*. New York: Wiley.

## Acknowledgements

The structure of this README is that of the template README of the Social Science Data Editors.
