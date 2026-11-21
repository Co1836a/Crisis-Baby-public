"""
Step 0.6: can lambda be told apart at all, before any regression?

beta and lambda are identified from experienced returns A(age, wave; lambda) after age and wave
averages are removed. If the demeaned A at two values of lambda are almost perfectly correlated
within a block of waves, no data on behaviour can separate those two values in that block.

This script uses only ages, survey years and the return series. For 2022 and 2025 it reads
age and weight from data/derived/holdout_open.dta (the whitelist, Step 0.8) and nothing else.

Two timing conventions are reported:
    thesis      most recent return for a survey in year t is the row labelled t-1 in the thesis
                series, i.e. January t-2 to January t-1 (calendar year t-2)
    calendar    most recent return is calendar year t-1 (January t-1 to January t)

Run from the project root:   python code/00_audit/mechanical_lambda_check.py
"""
import sys
from pathlib import Path

import numpy as np
import pandas as pd

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "code" / "lib"))
from holdout import load_holdout_open  # noqa: E402

RETURNS = "archive/thesis_2026-05/data_cleaned/Shiller_cleaned.csv"
GRID = "archive/thesis_2026-05/data_cleaned/scf_final_grid.dta"
WAVES = [1989, 1992, 1995, 1998, 2001, 2004, 2007, 2010, 2013, 2016, 2019, 2022, 2025]
AGES = np.arange(25, 76)
LAMBDAS = [0.0, 1.0, 1.2, 2.5]


def load_returns():
    """Row labelled y holds the real return from January y-1 to January y."""
    s = pd.read_csv(RETURNS)
    s.columns = [c.strip() for c in s.columns]
    return pd.Series(s["Real Stock Return"].values, index=np.floor(s["Date"]).astype(int))


def experience(ret, age, year, lam, shift):
    """A = sum_{k=1}^{age-1} (age-k)^lam * R[year-k+shift] / sum of weights."""
    k = np.arange(1, age)
    w = (age - k).astype(float) ** lam
    return float(np.sum(w * ret.reindex(year - k + shift).values) / w.sum())


def cell_weights():
    """Sum of implicate-1 survey weights by age and wave (25-75)."""
    g = pd.read_stata(GRID, columns=["y1", "year", "age", "wgt"], convert_categoricals=False)
    g = g[g.y1 % 10 == 1]
    parts = [g[["year", "age", "wgt"]]]
    e = load_holdout_open(["y1", "year", "age", "wgt"])      # whitelist only, heads aged 25-75
    parts.append(e[e.y1 % 10 == 1][["year", "age", "wgt"]])
    w = pd.concat(parts).groupby(["age", "year"]).wgt.sum().unstack().reindex(index=AGES, columns=WAVES)
    return w.fillna(0.0)


def demean(a, w):
    """Residual of a weighted regression of A on age and wave dummies (cells with zero weight dropped)."""
    ages, waves = a.shape
    ai, ti = np.meshgrid(np.arange(ages), np.arange(waves), indexing="ij")
    keep = w.ravel() > 0
    X = np.zeros((keep.sum(), ages + waves - 1))
    X[np.arange(keep.sum()), ai.ravel()[keep]] = 1
    tcol = ti.ravel()[keep]
    X[np.arange(keep.sum())[tcol > 0], ages + tcol[tcol > 0] - 1] = 1
    sw = np.sqrt(w.ravel()[keep])
    y = a.ravel()[keep]
    beta, *_ = np.linalg.lstsq(X * sw[:, None], y * sw, rcond=None)
    return y - X @ beta, w.ravel()[keep]


def wcorr(x, y, w):
    mx, my = np.average(x, weights=w), np.average(y, weights=w)
    cov = np.average((x - mx) * (y - my), weights=w)
    return cov / np.sqrt(np.average((x - mx) ** 2, weights=w) * np.average((y - my) ** 2, weights=w))


def wsd(x, w):
    return np.sqrt(np.average((x - np.average(x, weights=w)) ** 2, weights=w))


if __name__ == "__main__":
    ret = load_returns()
    W = cell_weights()
    blocks = [("pre-2008, 7 waves", WAVES[:7]), ("post-2008, 4 waves", WAVES[7:11]), ("post-2008, 6 waves", WAVES[7:]),
              ("all 11 waves", WAVES[:11]), ("all 13 waves", WAVES)]
    blocks += [(f"{WAVES[i]}-{WAVES[i + 3]}", WAVES[i:i + 4]) for i in range(len(WAVES) - 3)]
    for label, shift in (("thesis", 0), ("calendar", 1)):
        A = {lam: np.array([[experience(ret, a, t, lam, shift) for t in WAVES] for a in AGES]) for lam in LAMBDAS}
        print(f"\nTiming: {label}.  Demeaned A, household-weighted cells.  sd in percentage points.")
        print(f"  {'block':22s} corr(0,2.5) corr(0,1.2) corr(1.2,2.5)   sd A~(0)  sd A~(1.2)  sd A~(2.5)")
        for name, waves in blocks:
            cols = [WAVES.index(t) for t in waves]
            w = W.values[:, cols]
            r = {lam: demean(A[lam][:, cols], w) for lam in LAMBDAS}
            ww = r[0.0][1]
            print(f"  {name:22s} {wcorr(r[0.0][0], r[2.5][0], ww):10.3f} {wcorr(r[0.0][0], r[1.2][0], ww):11.3f} "
                  f"{wcorr(r[1.2][0], r[2.5][0], ww):13.3f} {100 * wsd(r[0.0][0], ww):10.3f} "
                  f"{100 * wsd(r[1.2][0], ww):11.3f} {100 * wsd(r[2.5][0], ww):11.3f}")
    print("\nMost recent return in each wave's history (real, %):")
    print("  wave      thesis timing   calendar timing")
    for t in WAVES:
        print(f"  {t}   {100 * ret[t - 1]:13.1f} {100 * ret[t]:17.1f}")
