"""Load the Stata-built household file with experienced returns, and build the thesis design matrix.

load_analysis() reads scf_households.dta and merges the experienced-return columns it is asked for from
experience_lookup.dta (year x age), both from one derived folder (data/derived/ for the main build,
data/derived/profiles/<name>/ for a profile). The result is the same table as Stata's scf_analysis.dta,
without reading that 0.3 GB file.

The design is the thesis participation probit (code/02_analysis/01_gate0_participation.do):
  A(lambda), log income and its square, year x log liquid assets and year x its square, age dummies
  (lowest age omitted), three education dummies, married, kids, kids squared, white, retired,
  self-employed, the pension controls, year dummies (first wave omitted), constant.
The pension controls follow the pension_control switch of config/config.do (plan Step 1.5; PENSION_CONTROLS
below; Stata twin: pension_controls in code/lib/estimate.do). thesis_design() defaults to the thesis set (DB
and DC pension indicators), which is what Gate 0 and the bridge table use; the Phase 1 scripts pass
cfg["pension_control"].
Columns that are constant within the sample (for example year dummies outside a subsample) are dropped,
as Stata does. Rows with a missing regressor are dropped, as Stata does.

Weights: normalise_weights() rescales to mean one on the pooled sample (one implicate), and the same
numbers are used in every subsample. The thesis used the raw, population-scale weights;
coefficients do not depend on the scale, log-likelihoods do.
"""
from pathlib import Path

import numpy as np
import pandas as pd

ROOT = Path(__file__).resolve().parents[2]
DERIVED = ROOT / "data" / "derived"

BASE_COLUMNS = ["y1", "yy1", "wgt", "year", "age", "stock_participation", "log_income", "log_liq",
                "married_d", "kids", "kids_sq", "race_white", "retired", "self_employed",
                "has_db_pension", "has_dc_pension"]
EDUC = ["hs", "somecol", "college"]
# Values of the pension_control switch -> control columns. Defined-benefit coverage is in every set.
PENSION_CONTROLS = {"thesis": ["has_db_pension", "has_dc_pension"],
                    "eligibility": ["has_db_pension", "plan_eligible"],
                    "offered": ["has_db_pension", "plan_offered"],
                    "none": ["has_db_pension"]}
# Household columns that the Phase 1 scripts load on top of BASE_COLUMNS (built since Step 1.5)
PENSION_COLUMNS = ["plan_eligible", "plan_offered"]


def load_analysis(a_columns, educ_coding, derived=DERIVED, extra=()):
    """Household rows with the base columns, the chosen education coding, `extra` household columns
    and the experienced-return columns `a_columns` (A_j, Apos_j, Aneg_j), sorted by year and y1."""
    derived = Path(derived)
    educ_cols = [f"educ_{e}_{educ_coding}" for e in EDUC]
    df = pd.read_stata(derived / "scf_households.dta", columns=BASE_COLUMNS + educ_cols + list(extra),
                       convert_categoricals=False)
    lookup = pd.read_stata(derived / "experience_lookup.dta", columns=["year", "age"] + list(a_columns))
    df = df.merge(lookup, on=["year", "age"], how="left", validate="many_to_one")
    if df[list(a_columns)].isna().any().any():
        raise ValueError("experience_lookup.dta does not cover every year and age of the household file")
    df = df.rename(columns={f"educ_{e}_{educ_coding}": f"educ_{e}" for e in EDUC})
    df["implicate"] = (df.y1 % 10).astype(int)
    return df.sort_values(["year", "y1"]).reset_index(drop=True)


def check_lookup(cfg, derived=DERIVED):
    """Stops if experience_lookup.dta was built on another lambda grid or return timing than config.do now
    sets (after a change to either, Stata must rebuild the data before Python reads it: decision 60).
    Compares the first and last grid columns of one cell with the value computed here."""
    from experience import SHIFT, experience, lambda_grid
    derived = Path(derived)
    grid = lambda_grid(cfg)
    last = f"A_{len(grid) - 1}"
    with pd.read_stata(derived / "experience_lookup.dta", iterator=True) as reader:
        names = set(reader.variable_labels())
    stale = last not in names or f"A_{len(grid)}" in names
    if not stale:
        r = pd.read_stata(derived / "returns_annual.dta").dropna(subset=["real_return"])
        returns = pd.Series(r.real_return.to_numpy(float), index=r.year.astype(int))
        year, age = cfg["waves"][-1], cfg["age_max"]
        cell = pd.read_stata(derived / "experience_lookup.dta", columns=["year", "age", "A_0", last])
        cell = cell[(cell.year == year) & (cell.age == age)].iloc[0]
        shift = SHIFT[cfg["return_timing"]]
        stale = (abs(cell["A_0"] - experience(returns, age, year, grid[0], shift)) > 1e-10
                 or abs(cell[last] - experience(returns, age, year, grid[-1], shift)) > 1e-10)
    if stale:
        raise RuntimeError("experience_lookup.dta does not match the lambda grid or the return timing in "
                           "config/config.do: rebuild the data (run_stata.bat) first")


def normalise_weights(w):
    """Weights rescaled to mean one on the rows passed (pass the pooled sample of one implicate)."""
    w = np.asarray(w, dtype=float)
    return w * len(w) / w.sum()


def thesis_design(d, pension="thesis", extra=()):
    """Regressors other than A, in the thesis order, constant last. Returns (matrix, names, row mask).
    `pension` is a value of the pension_control switch; `extra` names further control columns, placed
    after the pension controls."""
    if pension not in PENSION_CONTROLS:
        raise ValueError(f"pension_control must be one of {sorted(PENSION_CONTROLS)}, got {pension!r}")
    years = sorted(d.year.unique())
    ages = sorted(d.age.unique())
    li, ll = d.log_income.to_numpy(float), d.log_liq.to_numpy(float)
    cols, names = [li, li ** 2], ["log_income", "log_income_sq"]
    for yr in years:
        m = (d.year == yr).to_numpy(float)
        cols += [m * ll, m * ll ** 2]
        names += [f"liq_{yr}", f"liqsq_{yr}"]
    for a in ages[1:]:
        cols.append((d.age == a).to_numpy(float))
        names.append(f"age_{a}")
    for c in ([f"educ_{e}" for e in EDUC] + ["married_d", "kids", "kids_sq", "race_white", "retired", "self_employed"]
              + PENSION_CONTROLS[pension] + list(extra)):
        cols.append(d[c].to_numpy(float))
        names.append(c)
    for yr in years[1:]:
        cols.append((d.year == yr).to_numpy(float))
        names.append(f"year_{yr}")
    cols.append(np.ones(len(d)))
    names.append("_cons")
    X = np.column_stack(cols)
    rows = ~np.isnan(X).any(axis=1)
    keep = X[rows].std(axis=0) > 0
    keep[-1] = True
    return X[:, keep], [n for n, k in zip(names, keep) if k], rows
