"""Fits on each implicate and their combination, shared by the Phase 1 analysis scripts.

fit_implicates() fits the participation probit on each of the five implicates of one sample, with the
controls of thesis_design under the pension control it is told to use (cfg["pension_control"], or another
value for a robustness row) and the regressors it is given placed first, and returns for each implicate the
coefficients and robust covariance of those regressors and the log-likelihood. Weights are the SCF
weights divided by one constant (their mean on the pooled sample, implicate 1: `add_weights`), the same
in every sample and implicate, so log-likelihoods are on the scale where weights average one.

combine_coefficients() and the tests in rubin.py turn the five results into one estimate or test.
"""
from typing import NamedTuple, Optional

import numpy as np
import pandas as pd

from analysis_data import thesis_design
from models import average_marginal_effect, fit_fracprobit, fit_ols, fit_oprobit
from probit import fit_probit
from rubin import rubin_scalar

SAMPLES = ["pooled", "pre", "post"]
IMPLICATES = [1, 2, 3, 4, 5]
# Estimators by name (Steps 1.6 and 1.7): Stata's probit, regress, fracreg probit and oprobit, each with
# pweights and vce(robust). The ordered probit has no constant: its cut points take that place.
MODELS = {"probit": fit_probit, "ols": fit_ols, "fracprobit": fit_fracprobit, "oprobit": fit_oprobit}


class ImplicateFit(NamedTuple):
    coef: np.ndarray     # experience regressors, in the order given
    cov: np.ndarray      # their robust covariance
    loglik: float        # weights averaging one on the pooled sample
    n: int
    all_coef: np.ndarray
    ame: Optional[float] = None       # average marginal effect of the first regressor (probit, fracprobit)
    ame_var: Optional[float] = None   # its delta-method variance
    all_cov: Optional[np.ndarray] = None


def add_weights(df):
    """Adds `w`: wgt divided by its mean on the pooled sample of implicate 1 (normalise once)."""
    df["w"] = df.wgt / df.wgt[df.implicate == 1].mean()
    return df


def sample_mask(df, sample, cfg):
    post = df.year >= cfg["post_start"]
    return {"pooled": df.year > 0, "pre": ~post, "post": post}[sample]


def fit_implicates(df, mask, regressors, *, pension, outcome="stock_participation", robust=True, starts=None,
                   model="probit", extra=(), ame=False, keep_cov=False):
    """One ImplicateFit per implicate. `regressors` are column names; `pension` is a value of the
    pension_control switch (no default, so that no table falls back on the thesis control unnoticed);
    `starts` optional warm starts; `model` a key of MODELS; `extra` further control columns. ame=True adds
    the average marginal effect of the first regressor (probit and fractional probit only); keep_cov=True
    keeps the whole covariance matrix (for ratios of coefficients)."""
    fits = []
    for i, m in enumerate(IMPLICATES):
        d = df[(df.implicate == m) & mask]
        Xb, _, rows = thesis_design(d, pension, extra)
        assert rows.all()
        if model == "oprobit":
            Xb = Xb[:, :-1]
        X = np.column_stack([d[list(regressors)].to_numpy(float), Xb])
        y, w = d[outcome].to_numpy(float), d.w.to_numpy(float)
        res = MODELS[model](y, X, w, robust=robust, start=None if starts is None else starts[i])
        if not res.converged:
            raise RuntimeError(f"{model} did not converge (implicate {m})")
        k = len(regressors)
        effect = (None, None)
        if ame:
            assert model in ("probit", "fracprobit") and robust
            effect, se = average_marginal_effect(res.coef, res.cov, X, w, j=0)
            effect = (effect, se ** 2)
        fits.append(ImplicateFit(res.coef[:k], None if res.cov is None else res.cov[:k, :k],
                                 res.loglik, len(d), res.coef, effect[0], effect[1],
                                 res.cov if keep_cov else None))
    return fits


def combine_coefficients(fits, names):
    """Rubin's rules, one coefficient at a time: {name: Combined}."""
    return {name: rubin_scalar([f.coef[j] for f in fits], [f.cov[j, j] for f in fits])
            for j, name in enumerate(names)}


def contrast(fits, R):
    """R b and R V R' on each implicate, stacked for rubin_wald (R is restrictions x regressors)."""
    R = np.atleast_2d(np.asarray(R, dtype=float))
    return np.array([R @ f.coef for f in fits]), np.array([R @ f.cov @ R.T for f in fits])


def wald_one_implicate(fit, R):
    """Wald chi-squared of R b = 0 on a single implicate (what Stata's `test` reports after one probit)."""
    R = np.atleast_2d(np.asarray(R, dtype=float))
    q = R @ fit.coef
    return float(q @ np.linalg.solve(R @ fit.cov @ R.T, q))
