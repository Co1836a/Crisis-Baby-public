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

## raw/scf/extract_2025usd/  (empty: to download)

All waves 1989-2025 from the current Fed page, in 2025 dollars. Used after Gate 0.
For 2022 and 2025: download only. Do not open them; the build script reads them through a whitelist.

## raw/scf/replicate_weights/  (empty: to download)

The replicate-weight files for every wave, needed for Step 1.4.

## raw/shiller/

`Shiller.xls` as downloaded on 30 Jan 2026. The thesis did not read this file by code: the annual series
(`Shiller_cleaned.csv`) was built by hand in Excel. The hand-made intermediates are in
`archive/thesis_2026-05/data_shiller_manual/`. The new pipeline must build the series from the raw
file by code, and extend it to 2024.

## sealed/

2022 and 2025 variables that reveal participation. See `docs/holdout_disclosure_log.md`.
