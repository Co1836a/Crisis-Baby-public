# Crisis Babies

Has the link between lived stock-market returns and stock-market participation changed
since the 2000s, and why? Survey of Consumer Finances, 1989-2025. The project starts
from an undergraduate thesis (May 2026) that replicated and extended Malmendier and
Nagel (2011), and rebuilds it into a paper and a replication package.

Status: Phase 0 (set up and check) of the plan in `docs/`. Nothing in `code/01_build`
onward exists yet; the only code so far is the audit script in `code/00_audit`.

## Layout

| Folder | Contents | In git? |
| --- | --- | --- |
| `config/` | One file with every parameter: lambda grid, sample years, seeds, draws, cores, `holdout_open` | yes |
| `code/00_audit/` | Checks on the thesis numbers (Python, no Stata needed) | yes |
| `code/01_build/` | Clean the SCF, build experienced returns and exposure measures | yes |
| `code/02_analysis/` | Estimation, tests, bootstrap, simulation | yes |
| `code/03_output/` | Tables, figures, numbers quoted in the text | yes |
| `code/lib/` | Reusable functions | yes |
| `tests/` | Known-truth tests | yes |
| `data/raw/` | Downloads, never edited. See `data/README.md` | no |
| `data/derived/` | Built by code only | no |
| `data/sealed/` | 2022 and 2025 outcome and asset variables. Not read before Phase 4 | no |
| `output/` | `tables/`, `figures/`, `numbers/`, `logs/`, all written by code | yes |
| `paper/` | Paper source; reads `output/` | yes |
| `docs/` | Plan, thesis, audit, decision log, holdout disclosure log | yes |
| `archive/thesis_2026-05/` | The thesis code, logs and data exactly as they were. Read-only | code and logs only |

## Rules

1. Raw data is never edited. Everything in `data/derived/` and `output/` can be deleted and rebuilt.
2. All paths are relative to this folder.
3. Nothing runs from `archive/`. It is the record of what produced the thesis.
4. The 2022 and 2025 participation data stay sealed until Phase 4 (`docs/holdout_disclosure_log.md`).

## Data and software

To be completed at Gate 0, following the Social Science Data Editors README template:
data sources and download instructions, software versions, run times, and which script
makes each table and figure.
