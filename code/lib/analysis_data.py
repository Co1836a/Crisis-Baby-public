"""Load the Stata-built household file with experienced returns, and build the thesis design matrix.

load_analysis() reads scf_households.dta and merges the experienced-return columns it is asked for from
experience_lookup.dta (year x age), both from one derived folder (data/derived/ for the main build,
data/derived/profiles/<name>/ for a profile). The result is the same table as Stata's scf_analysis.dta,
without reading that 0.3 GB file.

The design is the thesis participation probit (code/02_analysis/01_gate0_participation.do):
  A(lambda), log income and its square, year x log liquid assets and year x its square, age dummies
  (lowest age omitted), three education dummies, married, kids, kids squared, white, retired,
  self-employed, DB and DC pension indicators, year dummies (first wave omitted), constant.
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


def normalise_weights(w):
    """Weights rescaled to mean one on the rows passed (pass the pooled sample of one implicate)."""
    w = np.asarray(w, dtype=float)
    return w * len(w) / w.sum()


def thesis_design(d):
    """Regressors other than A, in the thesis order, constant last. Returns (matrix, names, row mask)."""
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
    for c in [f"educ_{e}" for e in EDUC] + ["married_d", "kids", "kids_sq", "race_white", "retired",
                                            "self_employed", "has_db_pension", "has_dc_pension"]:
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
