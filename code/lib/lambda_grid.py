"""Profile log-likelihood over the lambda grid, with warm starts (Section 10.4 `grid_search`).

For each lambda_j the probit is refitted with A(lambda_j) as the first regressor and everything
else re-estimated. With warm=True the fits run along the grid in order and each one starts from
the previous solution: A changes little between neighbouring grid points, so each fit needs two or
three Newton steps instead of six or more. `start` seeds the first fit (or, if it is a matrix with
one row per grid point, every fit: used when a bootstrap draw starts from the full-sample solution).

skip_singular=True: a grid point where A is, to machine precision, a combination of the other regressors
gets a missing log-likelihood instead of stopping the search. This happens with exponential weights and a
large decay rate: all the weight is on the last year, so A is the same for everyone in a wave and the
year effects absorb it.
"""
from typing import NamedTuple

import numpy as np
from numpy.linalg import LinAlgError

from probit import fit_probit


class Profile(NamedTuple):
    loglik: np.ndarray      # (L,) log-likelihood at each lambda
    beta: np.ndarray        # (L,) coefficient on A
    coef: np.ndarray        # (L, k) all coefficients, A first
    iterations: np.ndarray  # (L,) Newton steps


def profile_lambda(y, X_base, A, w, start=None, warm=True, tol=1e-10, skip_singular=False, fit=fit_probit):
    """`fit` is the estimator: fit_probit, or one of code/lib/models.py (same call, same result fields)."""
    n, L = A.shape
    X = np.empty((n, X_base.shape[1] + 1))
    X[:, 1:] = X_base
    ll, beta, its = np.empty(L), np.empty(L), np.empty(L, dtype=int)
    coef = None                                # sized at the first fit: an ordered probit adds cut points
    start = None if start is None else np.asarray(start, dtype=float)
    previous = None
    for j in range(L):
        X[:, 0] = A[:, j]
        if start is not None and start.ndim == 2:
            b0 = start[j]                      # one start per grid point
        elif warm and previous is not None:
            b0 = previous                      # warm start along the grid
        else:
            b0 = start                         # first point, or every point when warm=False
        try:
            res = fit(y, X, w, start=b0, tol=tol)
        except LinAlgError:
            if not skip_singular:
                raise
            ll[j], beta[j], its[j] = np.nan, np.nan, 0
            if coef is not None:
                coef[j] = np.nan
            continue
        if not res.converged:
            raise RuntimeError(f"the fit did not converge at grid point {j}")
        if coef is None:
            coef = np.full((L, len(res.coef)), np.nan)
        ll[j], beta[j], its[j], coef[j] = res.loglik, res.coef[0], res.iterations, res.coef
        previous = res.coef
    return Profile(ll, beta, coef, its)


def best_lambda(loglik, lambdas):
    """Grid point with the highest log-likelihood (ties: the smallest lambda; missing values ignored)."""
    j = int(np.nanargmax(loglik))
    return j, float(lambdas[j])
