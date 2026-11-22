# Data

Nothing in this folder is in git. `raw/` holds downloads and is never edited; `derived/` is built by code.

## raw/scf/extract_2022usd/  (thesis vintage)

`rscfpYYYY.dta`, 1989-2019: the Fed's Summary Extract Public Data as downloaded for the thesis
(late 2025 / January 2026). All dollar variables are in 2022 dollars. Checked on 19 Nov 2026:
extract income / nominal income (X5729) is 2.4052 for every 1989 household and 1.4717 in 2007.

These files were opened and re-saved in Stata during the thesis (variable names converted to lower case),
so they are not byte-identical to the Fed's files. The Fed no longer serves this vintage: since the 2025
release (9 Oct 2026) every extract is in 2025 dollars. These copies are therefore the only way to
reproduce the thesis exactly. Keep a backup.

## raw/scf/full/

`pYYi6.dta`, 1989-2019: the full public datasets, nominal dollars. Used in the thesis only for X3014
(risk tolerance) and X3822 (stock mutual funds). Not vintage-dependent in principle; a fresh download
should match apart from any Fed revisions.

## raw/scf/extract_2025usd/

All waves 1989-2025 from the current Fed page, in 2025 dollars (downloaded 20 Nov 2026). For 1989-2019 these
are the thesis extracts times 1.0944, same households (`docs/phase0_checks.md`). The main build reads these
since 22 Nov 2026 (`docs/bridge_table.md`, step 6); the 2022-dollar files are read only by the thesis profile.
For 2022 and 2025: never opened by hand. `code/01_build/04_holdout_waves.do` reads only the whitelist
(`holdout_whitelist` in `config/config.do`); the full files `p22i6.dta` and `p25i6.dta` are read only by the
sealed part of that script, which runs only when `holdout_open` is 1.

## raw/scf/replicate_weights/

Replicate-weight files for all 13 waves (downloaded 21 Nov 2026), needed for Step 1.4. Twelve are named
`pYY_rw1.dta`; the 2001 file is `scf2001rw1s.dta`, as the Fed's archive names it. Each holds one row per
household of implicate 1, the identifiers, 999 replicate weights (`wt1b1`-`wt1b999`) and 999 multiplicities
(`mm1`-`mm999`; both missing when the household was not drawn in that replicate). Names are lower case in 2001
and 2019 and upper case otherwise; the 1989 file names the identifiers `X1` (implicate) and `XX1` (household).
The weight of replicate r is `wt1b`r x `mm`r (`code/lib/replicate.py`).

## raw/shiller/

`Shiller.xls` as downloaded on 30 Jan 2026. The thesis did not read this file by code: the annual series
(`Shiller_cleaned.csv`) was built by hand in Excel. The hand-made intermediates are in
`archive/thesis_2026-05/data_shiller_manual/`. The new pipeline must build the series from the raw
file by code, and extend it to 2024.

## derived/holdout_open.dta

2022 and 2025, whitelist only: identifiers, weight, age, education, race, marital status, children, and the
controls built from them, for all heads aged 25-75 (no sample rule). Experienced returns for these waves are
in `derived/experience_lookup.dta`.

## sealed/

2022 and 2025 variables that reveal participation. Empty until Phase 4: the sealed part of the build runs
only when `holdout_open` is 1, and only `use_sealed` (Stata) or `holdout.load_sealed()` (Python) may load it.
See `docs/holdout_disclosure_log.md`.
