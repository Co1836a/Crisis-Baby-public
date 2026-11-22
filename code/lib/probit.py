"""Weighted probit by Newton-Raphson, with warm starts (plan Step 0.3, Section 10.4 `fit_probit`).

fit_probit(y, X, w, start=None) maximises  sum_i w_i log Phi(q_i x_i'b),  q_i = 2 y_i - 1.

- Newton steps use the exact Hessian, which is negative definite for the probit, so each step is
  solved by Cholesky. A step that lowers the log-likelihood is halved (rarely needed).
- Convergence is judged by the Newton decrement g'H^{-1}g on weights rescaled to mean one, so the
  tolerance means the same thing whatever the scale of the weights. The returned log-likelihood is
  on the caller's weight scale (population scale if the raw SCF weights are passed).
- `start` is the warm start: the solution of a nearby problem (the previous lambda on a grid, or
  the full-sample fit for a bootstrap draw). For a fixed design the probit log-likelihood is
  globally concave, so the start changes only the number of iterations, never the answer.
- robust=True adds the sandwich covariance with Stata's n/(n-1) factor, which is what
  `probit ... [pw=w], vce(robust)` reports. Rows with zero weight count in n only if passed, so
  drop them first if they are not real observations (bootstrap draws do this).
- cluster=<group of each row> gives the clustered sandwich instead (scores summed within groups),
  with Stata's G/(G-1) factor for maximum-likelihood models: `probit ..., vce(cluster g)`.

Assumptions: y is 0/1; X has full column rank on the rows with positive weight.
"""
from typing import NamedTuple, Optional

import numpy as np
from scipy.linalg import cho_factor, cho_solve
from scipy.special import log_ndtr

_LOG_SQRT_2PI = 0.5 * np.log(2 * np.pi)


class ProbitResult(NamedTuple):
    coef: np.ndarray            # k coefficients
    loglik: float               # weighted log-likelihood, caller's weight scale
    iterations: int             # number of Newton steps (Hessian evaluations)
    converged: bool
    cov: Optional[np.ndarray]   # robust covariance, or None


def _pieces(q, xb, w):
    """Log-likelihood terms and the signed inverse Mills ratio lambda = q phi(z)/Phi(z), z = q xb."""
    z = q * xb
    logcdf = log_ndtr(z)
    lam = q * np.exp(-0.5 * z * z - _LOG_SQRT_2PI - logcdf)
    return float(w @ logcdf), lam


def fit_probit(y, X, w, start=None, tol=1e-10, max_iter=100, robust=False, cluster=None):
    y = np.asarray(y, dtype=float)
    X = np.asarray(X, dtype=float)
    w = np.asarray(w, dtype=float)
    n = len(y)
    scale = w.sum() / n                    # internal weights have mean one
    wi = w / scale
    q = 2.0 * y - 1.0
    b = np.zeros(X.shape[1]) if start is None else np.array(start, dtype=float)
    xb = X @ b
    ll, lam = _pieces(q, xb, wi)
    converged = False
    it = 0
    for it in range(1, max_iter + 1):
        grad = X.T @ (wi * lam)
        h = wi * lam * (lam + xb)
        Xs = X * np.sqrt(h)[:, None]
        chol = cho_factor(Xs.T @ Xs, check_finite=False)
        step = cho_solve(chol, grad, check_finite=False)
        decrement = float(grad @ step)
        t = 1.0
        while True:
            b_new = b + t * step
            xb_new = X @ b_new
            ll_new, lam_new = _pieces(q, xb_new, wi)
            if ll_new >= ll - 1e-12 * abs(ll) or t < 1e-6:
                break
            t *= 0.5
        b, xb, ll, lam = b_new, xb_new, ll_new, lam_new
        if decrement < tol and t == 1.0:
            converged = True
            break
    cov = None
    if robust or cluster is not None:
        h = wi * lam * (lam + xb)
        Xs = X * np.sqrt(h)[:, None]
        hinv = np.linalg.inv(Xs.T @ Xs)
        s = X * (wi * lam)[:, None]
        if cluster is None:
            cov = hinv @ (s.T @ s) @ hinv * n / (n - 1)
        else:
            groups = np.unique(np.asarray(cluster), return_inverse=True)[1]
            g = int(groups.max()) + 1
            S = np.zeros((g, X.shape[1]))
            np.add.at(S, groups, s)
            cov = hinv @ (S.T @ S) @ hinv * g / (g - 1)
    return ProbitResult(b, ll * scale, it, converged, cov)
