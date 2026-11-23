"""SCF replicate weights and survey-design standard errors (plan Step 1.4).

Files: data/raw/scf/replicate_weights/pYY_rw1.dta; 2001 is scf2001rw1s.dta, as the Fed's archive names it
(decision 41). Each holds one row per household (implicate 1: Y1 = 10 YY1 + 1), 999 bootstrap replicate
weights WT1B1-WT1B999 and multiplicities MM1-MM999: how many times the household was drawn in the replicate,
missing when it was not drawn. The 1989 file names its identifiers X1 and XX1, in upper case.

Weight of replicate r: WT1Br x MMr, and 0 when missing. It sums to the population in every replicate, as the
full weight X42001 does (2019: 1.286e8 to within 0.02%; WT1Br alone sums to about 9e7), so it is on the scale
of X42001, five times the summary extract's WGT. The scale does not change coefficients.

Variance. The Fed estimates sampling variance on the first implicate only and imputation variance across the
five implicates, corrected by 1 + 1/5 (Standard Error Documentation). The formula is that of the open-source
scf_MIcombine and its svrepdesign (rscales 1/998, centred on the mean of the replicates):

    V_rep = sum_r (theta_r - mean_r theta_r)^2 / (R - 1)     theta_r: implicate 1, weight of replicate r
    T     = V_rep + (1 + 1/M) B                              B: variance of the M full-sample estimates

V_rep takes the place of the mean within-implicate (model) variance of Rubin's rules, so combine() is
rubin_scalar with V_rep as the within part, and its degrees of freedom follow.
"""
from pathlib import Path

import numpy as np
import pandas as pd

from bootstrap import worker_pool
from probit import fit_probit
from rubin import rubin_scalar

ROOT = Path(__file__).resolve().parents[2]
FOLDER = ROOT / "data" / "raw" / "scf" / "replicate_weights"


def replicate_file(wave, folder=FOLDER):
    wave = int(wave)
    return Path(folder) / ("scf2001rw1s.dta" if wave == 2001 else f"p{wave % 100:02d}_rw1.dta")


def read_wave(wave, folder=FOLDER):
    """One wave: (yy1 (n,) int64, replicate weights (n, R) float32 in the order r = 1..R)."""
    path = replicate_file(wave, folder)
    with pd.read_stata(path, iterator=True) as reader:
        lower = {name.lower(): name for name in reader.variable_labels()}
    household = lower.get("yy1", lower.get("xx1"))
    if household is None:
        raise KeyError(f"{path.name}: no household identifier (YY1 or XX1)")
    n_rep = sum(1 for name in lower if name.startswith("wt1b"))
    wt = [lower[f"wt1b{r}"] for r in range(1, n_rep + 1)]
    mm = [lower[f"mm{r}"] for r in range(1, n_rep + 1)]
    d = pd.read_stata(path, columns=[household] + wt + mm, convert_categoricals=False)
    w, m = d[wt].to_numpy(np.float64), d[mm].to_numpy(np.float64)
    if (np.isnan(w) != np.isnan(m)).any():
        raise ValueError(f"{path.name}: a weight is missing where its multiplicity is not, or the reverse")
    ids = d[household].to_numpy(np.int64)
    if len(np.unique(ids)) != len(ids):
        raise ValueError(f"{path.name}: a household appears twice")
    return ids, (np.nan_to_num(w) * np.nan_to_num(m)).astype(np.float32)


def load_replicate_weights(year, yy1, folder=FOLDER):
    """Replicate weights of the given households (any order, one row each): (n, R) float32, row i for
    household (year[i], yy1[i]). Every household must be in its wave's file."""
    year, yy1 = np.asarray(year, np.int64), np.asarray(yy1, np.int64)
    out = None
    for wave in np.unique(year):
        ids, rw = read_wave(wave, folder)
        if out is None:
            out = np.zeros((len(year), rw.shape[1]), np.float32)
        elif rw.shape[1] != out.shape[1]:
            raise ValueError(f"{wave}: {rw.shape[1]} replicates, other waves {out.shape[1]}")
        rows = np.flatnonzero(year == wave)
        pos = pd.Index(ids).get_indexer(yy1[rows])
        if (pos < 0).any():
            raise KeyError(f"{wave}: {(pos < 0).sum()} households are not in {replicate_file(wave, folder).name}")
        out[rows] = rw[pos]
    return out


def replicate_variance(estimates):
    """Sampling variance from replicate estimates (R,): divisor R - 1, centred on their mean."""
    return float(np.var(np.asarray(estimates, dtype=float), ddof=1))


def combine(full_estimates, replicate_estimates):
    """Estimate and standard error: the mean of the M full-sample estimates (one per implicate), and
    T = V_rep + (1 + 1/M) B. Returns rubin.Combined, whose `within` is V_rep."""
    full = np.asarray(full_estimates, dtype=float)
    return rubin_scalar(full, np.full(len(full), replicate_variance(replicate_estimates)))


# --- replicate fits, serially or in worker processes ------------------------------------------------------
_DATA = {}


def _init(y, X, start, column, fit, stat):
    _DATA.update(y=y, X=X, start=start, column=column, fit=fit, stat=stat)


def _fit_block(W):
    y, X, start, column, fit, stat = (_DATA[k] for k in ("y", "X", "start", "column", "fit", "stat"))
    out = []
    for r in range(W.shape[1]):
        keep = W[:, r] > 0
        w = W[keep, r].astype(np.float64)
        res = fit(y[keep], X[keep], w, start=start)
        if not res.converged:
            raise RuntimeError("a replicate fit did not converge")
        out.append(res.coef[column] if stat is None else stat(res.coef, X[keep], w))
    return np.array(out, dtype=float)


def fit_replicates(y, X, W, start, column=0, fit=fit_probit, jobs=1, block=50, stat=None):
    """Coefficient `column` with each replicate weight (the columns of W), households with weight 0 left out
    (they are not in that replicate's sample), each fit started from `start` (the full-sample fit on the same
    rows). `fit` is fit_probit or an estimator of models.py. jobs > 1 runs blocks of replicates in parallel;
    the result does not depend on jobs or block. Returns (R,).
    `column` may be a list of columns: the result is then (R, len(column)). `stat`, if given, replaces the
    coefficient: a function (coefficients, X, w) of the replicate's fit, its rows and its weights that returns
    a number or a vector (for example an average marginal effect); it must be defined at the top level of a
    module, so that worker processes can load it."""
    y, X, W = np.asarray(y, float), np.asarray(X, float), np.asarray(W)
    blocks = [W[:, i:i + block] for i in range(0, W.shape[1], block)]
    if jobs <= 1:
        _init(y, X, start, column, fit, stat)
        return np.concatenate([_fit_block(b) for b in blocks])
    with worker_pool(jobs, _init, (y, X, start, column, fit, stat)) as pool:
        return np.concatenate(list(pool.map(_fit_block, blocks)))


def coef_and_ame(coef, X, w):
    """A ready-made `stat` for fit_replicates after a probit: the coefficient of the first regressor and its
    average marginal effect, coef[0] x the weighted mean of phi(xb) (models.average_marginal_effect)."""
    xb = X @ coef
    return np.array([coef[0], coef[0] * float(w @ np.exp(-0.5 * xb * xb)) / np.sqrt(2 * np.pi) / w.sum()])
