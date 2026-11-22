"""Rubin's (1987) rules for one coefficient (Python twin of code/lib/rubin.do).

Total variance T = mean within-implicate variance + (1 + 1/M) * between-implicate variance.
Degrees of freedom: (M-1) * (1 + 1/r)^2 with r = (1 + 1/M) B / W.
"""
from typing import NamedTuple

import numpy as np


class Combined(NamedTuple):
    b: float
    se: float
    within: float
    between: float
    df: float


def rubin_scalar(estimates, variances):
    b, v = np.asarray(estimates, dtype=float), np.asarray(variances, dtype=float)
    m = len(b)
    within, between = v.mean(), b.var(ddof=1)
    total = within + (1 + 1 / m) * between
    r = (1 + 1 / m) * between / within
    df = np.inf if r == 0 else (m - 1) * (1 + 1 / r) ** 2
    return Combined(float(b.mean()), float(np.sqrt(total)), float(within), float(between), float(df))


class WaldTest(NamedTuple):
    stat: float      # D1, compared with F(k, df)
    k: int           # number of restrictions
    df: float        # denominator degrees of freedom
    p: float
    r1: float        # relative increase in variance due to imputation, averaged over the restrictions
    estimate: np.ndarray   # combined estimates (k,)
    total: np.ndarray      # (1 + r1) * mean within-implicate covariance (k, k)


def rubin_wald(estimates, covariances, null=None):
    """Test of k restrictions across M implicates: D1 of Li, Raghunathan and Rubin (1991).

    estimates    M x k: the k quantities being tested, one row per implicate (for example R b_m)
    covariances  M x k x k: their covariance matrix within each implicate (R V_m R')
    null         k values under the null (default zeros)

        D1 = (Qbar - Q0)' Ubar^{-1} (Qbar - Q0) / (k (1 + r1)),   r1 = (1 + 1/M) tr(B Ubar^{-1}) / k

    Ubar is the mean within-implicate covariance and B the between-implicate covariance. D1 is compared
    with F(k, df), df as in Stata's `mi test`: with t = k(M - 1), df = 4 + (t - 4)[1 + (1 - 2/t)/r1]^2
    if t > 4, and t (1 + 1/k)(1 + 1/r1)^2 / 2 otherwise. For k = 1 this is Rubin's t test squared:
    D1 = b^2 / T with T and df as in rubin_scalar.
    """
    from scipy.stats import f as f_dist
    q = np.atleast_2d(np.asarray(estimates, dtype=float))
    u = np.asarray(covariances, dtype=float)
    m, k = q.shape
    u = u.reshape(m, k, k)
    qbar, ubar = q.mean(axis=0), u.mean(axis=0)
    dev = q - qbar
    b = dev.T @ dev / (m - 1)
    d = qbar - (0.0 if null is None else np.asarray(null, dtype=float))
    r1 = (1 + 1 / m) * np.trace(np.linalg.solve(ubar, b)) / k
    stat = float(d @ np.linalg.solve(ubar, d)) / (k * (1 + r1))
    t = k * (m - 1)
    if r1 == 0:
        df = np.inf
    elif t > 4:
        df = 4 + (t - 4) * (1 + (1 - 2 / t) / r1) ** 2
    else:
        df = t * (1 + 1 / k) * (1 + 1 / r1) ** 2 / 2
    p = float(f_dist.sf(stat, k, df)) if np.isfinite(df) else float(f_dist.sf(stat, k, 1e12))
    return WaldTest(stat, k, float(df), p, float(r1), qbar, (1 + r1) * ubar)


def rubin_interval(combined, level=0.95):
    """Confidence interval for a rubin_scalar result, from the t distribution with its degrees of freedom."""
    from scipy.stats import norm, t as t_dist
    crit = norm.ppf(0.5 + level / 2) if not np.isfinite(combined.df) else t_dist.ppf(0.5 + level / 2, combined.df)
    return combined.b - crit * combined.se, combined.b + crit * combined.se
