"""
Gate 0 preview: reproduce the thesis's core participation estimates without Stata.

What it does
    Fits the thesis participation probit (Block_B2 / Block_C specification) with a
    hand-written weighted Newton-Raphson probit, combines the five implicates with
    Rubin's rules, and compares the results with the numbers printed in the thesis.

Why it exists
    The cleaned dataset left in the old folder (rebuilt 28 Apr 2026) codes education
    from EDCL. The thesis regressions were run earlier, on dummies built from EDUC
    (educ==12 / ==13 / ==14). This script rebuilds both codings and shows which one
    the thesis tables correspond to.  See docs/thesis_audit_2026-11-19.md.

Inputs (all read-only)
    archive/thesis_2026-05/data_cleaned/scf_final_grid.dta   thesis analysis file
    data/raw/scf/extract_2022usd/rscfpYYYY.dta               for EDUC and EDCL

Run from the project root:   python code/00_audit/reproduce_thesis_core.py
Needs numpy, pandas and scipy. Since 21 Nov 2026 the probit is code/lib/probit.py. Weights are the raw SCF weights (population scale),
as in the thesis; the log-likelihoods are therefore on the population scale.
"""
import math
import sys
import time
from pathlib import Path

import numpy as np
import pandas as pd

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "code" / "lib"))
from probit import fit_probit as _fit_probit  # noqa: E402

GRID = "archive/thesis_2026-05/data_cleaned/scf_final_grid.dta"
RAW = "data/raw/scf/extract_2022usd"
WAVES = [1989, 1992, 1995, 1998, 2001, 2004, 2007, 2010, 2013, 2016, 2019]



def fit_probit(y, X, w, start=None):
    """Now code/lib/probit.py; returns (coefficients, robust covariance, log-likelihood, iterations)."""
    r = _fit_probit(y, X, w, start=start, robust=True)
    return r.coef, r.cov, r.loglik, r.iterations


def design(d, xvar):
    """Thesis $controls_part: income, year-interacted liquid assets, age dummies,
    education, demographics, pension indicators, year effects, constant."""
    cols, names = [d[xvar].values, d.log_income.values, d.log_income.values ** 2], [xvar, "log_income", "log_income_sq"]
    years = sorted(d.year.unique())
    for yr in years:
        m = (d.year == yr).values.astype(float)
        cols += [m * d.log_liq.values, m * d.log_liq.values ** 2]
        names += [f"liq_{yr}", f"liqsq_{yr}"]
    for a in sorted(d.age.unique())[1:]:
        cols.append((d.age == a).values.astype(float)); names.append(f"age_{a}")
    for c in ["educ_hs", "educ_somecol", "educ_college"]:
        cols.append(d[c].values); names.append(c)
    cols.append((d.married == 1).values.astype(float)); names.append("married_d")
    for c in ["kids", "kids_sq", "race_white", "retired", "self_employed", "has_db_pension", "has_dc_pension"]:
        cols.append(d[c].values); names.append(c)
    for yr in years[1:]:
        cols.append((d.year == yr).values.astype(float)); names.append(f"year_{yr}")
    cols.append(np.ones(len(d))); names.append("_cons")
    return np.column_stack(cols).astype(float), names


def rubin(estimates, variances):
    b, v = np.array(estimates), np.array(variances)
    total = v.mean() + (1 + 1 / len(b)) * b.var(ddof=1)
    return b.mean(), math.sqrt(total)


def lam_var(lam):
    """Thesis naming: 1.2 -> experience_1_2, 0.6 -> experience__6, 1.0 -> experience_1."""
    t = ("%g" % lam).replace(".", "_")
    return "experience_" + ("_" + t[2:] if 0 < lam < 1 else t)


def load():
    need = ["y1", "wgt", "year", "age", "stock_participation", "log_income", "log_liq", "married", "kids", "kids_sq",
            "race_white", "retired", "self_employed", "has_db_pension", "has_dc_pension"]
    need += [lam_var(l) for l in (0.0, 0.6, 1.0, 1.2)]
    df = pd.read_stata(GRID, columns=need, convert_categoricals=False)
    raw = []
    for yr in WAVES:
        e = pd.read_stata(f"{RAW}/rscfp{yr}.dta", columns=["y1", "educ", "edcl"], convert_categoricals=False)
        e["year"] = yr
        raw.append(e)
    df = df.merge(pd.concat(raw), on=["year", "y1"], how="left", validate="1:1")
    df["imp"] = df.y1 % 10
    return df


def set_coding(df, coding):
    if coding == "corrected":      # EDCL: 1 no HS, 2 HS, 3 some college, 4 college degree
        hs, sc, co = df.edcl == 2, df.edcl == 3, df.edcl == 4
    else:                          # thesis runs: EDUC is a 1-14 category code, not years
        hs, sc, co = df.educ == 12, df.educ == 13, df.educ == 14
    df["educ_hs"], df["educ_somecol"], df["educ_college"] = hs.astype(float), sc.astype(float), co.astype(float)


def estimate(df, lam, mask, weighted=True):
    out = []
    for m in range(1, 6):
        d = df[(df.imp == m) & mask]
        X, names = design(d, lam_var(lam))
        keep = X.std(0) > 0
        keep[-1] = True
        X = X[:, keep]
        w = d.wgt.values if weighted else np.ones(len(d))
        b, cov, ll, _ = fit_probit(d.stock_participation.values.astype(float), X, w)
        out.append((b[0], cov[0, 0], ll, len(d)))
    beta, se = rubin([o[0] for o in out], [o[1] for o in out])
    return beta, se, out[0]


if __name__ == "__main__":
    df = load()
    pooled, pre, post = df.year > 0, df.year <= 2007, df.year >= 2010
    cases = [("Table 2 pooled, lambda 1.0", 1.0, pooled, "7.991 (1.689)   44,473   -78,378,424"),
             ("Table 3 pre-2008, lambda 1.2", 1.2, pre, "8.985 (2.199)   23,686   -48,335,999"),
             ("Table 3 post-2008, lambda 0.0", 0.0, post, "3.410 (2.538)   20,787   -29,693,306")]
    for coding in ("thesis", "corrected"):
        set_coding(df, coding)
        print(f"\nEducation coding: {coding}")
        print(f"  {'':30s} {'beta (se), Rubin':>18s} {'N imp.1':>9s} {'LL imp.1':>14s}    thesis: beta (se), N, LL (Table 10)")
        for label, lam, mask, target in cases:
            beta, se, first = estimate(df, lam, mask)
            print(f"  {label:30s} {beta:9.3f} ({se:.3f}) {first[3]:9,d} {first[2]:14,.0f}    {target}")

    set_coding(df, "thesis")
    print("\nLR statistic in Section 5.3 (thesis: 162.01). Implicate 1, pre lambda 1.2, post lambda 0.0")
    for weighted in (False, True):
        for lam_pool in (0.6, 1.0):
            ll = [estimate(df, l, m, weighted)[2][2] for l, m in ((lam_pool, pooled), (1.2, pre), (0.0, post))]
            lr = -2 * (ll[0] - ll[1] - ll[2])
            mean_w = df.wgt[df.imp == 1].mean()
            note = f"  = {lr / mean_w:8.2f} with weights rescaled to mean one" if weighted else ""
            print(f"  weights={'yes' if weighted else 'no ':3s} pooled lambda={lam_pool}:  LR = {lr:14,.2f}{note}")

    d = df[df.imp == 1]
    X, _ = design(d, lam_var(1.0))
    t0 = time.time()
    for _ in range(5):
        fit_probit(d.stock_participation.values.astype(float), X, d.wgt.values)
    print(f"\nTiming: {(time.time() - t0) / 5:.2f} s per cold-start fit (N={len(d):,}, k={X.shape[1]})")
