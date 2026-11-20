# Thesis archive (May 2026): read-only

A copy of the material behind "From Depression Babies to Crisis Babies" (EC331 thesis, 1 May 2026),
taken on 19 Nov 2026 from `C:\Users\chb26\OneDrive\Desktop\3-Research & RA\EME`. File modification
times were preserved, because they are the evidence for what was run when. All 247 copied files were
checked against the originals. Nothing here should be edited, and nothing runs from here: the scripts
contain absolute paths to a folder that no longer exists (`...\Desktop\EME`).

| Folder | Source in the old folder | Notes |
| --- | --- | --- |
| `code/` | `Code/` without `ALP/` | `Modified/` holds the versions behind the thesis. The top level and `Obsolete/` are earlier versions |
| `output/` | `Output/` | `Modified/` holds the logs and tables behind the thesis |
| `data_cleaned/` | `Dataset/Cleaned/` | `scf_final.dta`, `scf_final_grid.dta` (rebuilt 28 Apr 2026), `macro_lags.dta`, `Shiller_cleaned.csv` |
| `data_temp/` | `Dataset/Temp/` | Per-wave cleaned files and `scf_pooled.dta`. `scf_with_lags.dta` (285 MB) was not copied; it can be rebuilt |
| `data_shiller_manual/` | `Dataset/Raw/Shiller/` | The hand-made Excel steps from `Shiller.xls` to `Shiller_cleaned.csv` |
| `mn2011_package/` | top level | Malmendier and Nagel's own code. `supas.dta` is an unrelated teaching dataset that sat next to it |
| `writing/` | `Writing/` and top-level drafts | Proposal, literature notes, first draft, year-end slides |

Not copied: `Code/ALP`, `Dataset/Stata/American Life Panel`, `Dataset/Stata/UK Data Service` (other projects),
`Literature/` (PDFs), SCF 1983 and 1986, `p92i4.dta`, `2019/temp_scf_setup.dta`, and one unrelated note.
The raw SCF files for 1989-2019 are in `data/raw/scf/`.

**Important.** The cleaned datasets here are not the data the thesis tables were estimated on.
See `docs/thesis_audit_2026-11-19.md`.
