"""Weighted estimators other than the probit, each a Python twin of a Stata command (plan Steps 1.6, 1.7).

    fit_ols         regress y x [pw=w], vce(robust)              risky share among participants; LPM
    fit_fracprobit  fracreg probit y x [pw=w], vce(robust)       risky share of all households (y in [0, 1])
    fit_oprobit     oprobit y x [pw=w], vce(robust)              risk tolerance (ordered categories)
    fit_hetprobit   hetprobit y x [pw=w], het(z) vce(robust)     probit whose error scale differs by group
    average_marginal_effect                                      margins, dydx(x_j) after a probit-type fit

Every function takes y, X, w (and an optional warm start) and returns a ModelResult: coefficients in the
order of the columns of X (fit_oprobit: then the cut points), the log-likelihood on the caller's weight
scale, and the robust (sandwich) covariance with Stata's small-sample factor: n/(n-k) for the regression,
n/(n-1) for the likelihood models. X carries its own constant, except for fit_oprobit, whose constant is the
cut points. The first three objectives are concave, so the start changes the number of steps, never the
answer; the heteroskedastic probit is not, and starts from the probit.
"""
from typing import NamedTuple, Optional

import numpy as np
from scipy.linalg import cho_factor, cho_solve
from scipy.special import log_ndtr, ndtr

_LOG_SQRT_2PI = 0.5 * np.log(2 * np.pi)


class ModelResult(NamedTuple):
    coef: np.ndarray
    loglik: float
    iterations: int
    converged: bool
    cov: Optional[np.ndarray]


def _phi(z):
    return np.exp(-0.5 * z * z - _LOG_SQRT_2PI)


def _mills(z):
    """phi(z)/Phi(z), stable in both tails."""
    return np.exp(-0.5 * z * z - _LOG_SQRT_2PI - log_ndtr(z))


def _newton(objective, b, tol, max_iter):
    """Newton-Raphson for a concave objective. objective(b) returns (value, gradient, minus the Hessian),
    all on weights that average one. A step that lowers the value is halved. Converged when the Newton
    decrement g'H^{-1}g is below tol on a full step (the rule of probit.fit_probit)."""
    value, grad, neg_hess = objective(b)
    for it in range(1, max_iter + 1):
        step = cho_solve(cho_factor(neg_hess, check_finite=False), grad, check_finite=False)
        decrement = float(grad @ step)
        t = 1.0
        while True:
            b_new = b + t * step
            new = objective(b_new)
            if (np.isfinite(new[0]) and new[0] >= value - 1e-12 * abs(value)) or t < 1e-6:
                break
            t *= 0.5
        b, (value, grad, neg_hess) = b_new, new
        if decrement < tol and t == 1.0:
            return b, value, it, True
    return b, value, max_iter, False


def _sandwich(neg_hess, scores, n):
    hinv = np.linalg.inv(neg_hess)
    return hinv @ (scores.T @ scores) @ hinv * n / (n - 1)


def fit_ols(y, X, w, start=None, tol=None, robust=True):
    """Weighted least squares. The log-likelihood is the normal one with the error variance at its weighted
    estimate, sigma2 = sum(w e^2)/sum(w): -(sum(w)/2)(log(2 pi sigma2) + 1). It ranks models as the weighted
    R-squared does. `start` and `tol` are accepted and ignored (same call as the likelihood models)."""
    y, X, w = (np.asarray(a, dtype=float) for a in (y, X, w))
    n, k = X.shape
    Xw = X * w[:, None]
    xtx = Xw.T @ X
    b = np.linalg.solve(xtx, Xw.T @ y)
    e = y - X @ b
    sigma2 = float(w @ (e * e)) / w.sum()
    loglik = -0.5 * w.sum() * (np.log(2 * np.pi * sigma2) + 1)
    cov = None
    if robust:
        xinv = np.linalg.inv(xtx)
        s = Xw * e[:, None]
        cov = xinv @ (s.T @ s) @ xinv * n / (n - k)
    return ModelResult(b, loglik, 1, True, cov)


def fit_fracprobit(y, X, w, start=None, tol=1e-10, max_iter=100, robust=True):
    """Fractional probit (Papke and Wooldridge 1996): maximises sum w [y log Phi(xb) + (1-y) log Phi(-xb)]
    for y anywhere in [0, 1]. With y in {0, 1} it is the probit."""
    y, X, w = (np.asarray(a, dtype=float) for a in (y, X, w))
    n = len(y)
    scale = w.sum() / n
    wi = w / scale

    def pieces(b):
        xb = X @ b
        m1, m0 = _mills(xb), _mills(-xb)
        value = float(wi @ (y * log_ndtr(xb) + (1 - y) * log_ndtr(-xb)))
        score = y * m1 - (1 - y) * m0
        curv = y * m1 * (xb + m1) + (1 - y) * m0 * (m0 - xb)       # minus the second derivative, >= 0
        return value, score, curv

    def objective(b):
        value, score, curv = pieces(b)
        return value, X.T @ (wi * score), (X * (wi * curv)[:, None]).T @ X

    b0 = np.zeros(X.shape[1]) if start is None else np.array(start, dtype=float)
    b, value, it, converged = _newton(objective, b0, tol, max_iter)
    cov = None
    if robust:
        _, score, curv = pieces(b)
        cov = _sandwich((X * (wi * curv)[:, None]).T @ X, X * (wi * score)[:, None], n)
    return ModelResult(b, value * scale, it, converged, cov)


def fit_oprobit(y, X, w, start=None, tol=1e-10, max_iter=100, robust=True):
    """Ordered probit. y takes J ordered values (any numbers; their sorted order is used); X has no constant.
    P(y = j) = Phi(c_j - xb) - Phi(c_{j-1} - xb), c_0 = -inf, c_J = +inf. Returns the k slopes followed by
    the J - 1 cut points, as Stata does."""
    y, X, w = (np.asarray(a, dtype=float) for a in (y, X, w))
    n, k = X.shape
    levels, cat = np.unique(y, return_inverse=True)
    J = len(levels)
    if J < 3:
        raise ValueError("fit_oprobit needs at least three categories")
    scale = w.sum() / n
    wi = w / scale
    rows = np.arange(n)
    has_up, has_lo = cat < J - 1, cat > 0
    # Derivative of the upper (lower) bound u = c_cat - xb (l = c_{cat-1} - xb) with respect to (b, c)
    Zu = np.zeros((n, k + J - 1))
    Zl = np.zeros((n, k + J - 1))
    Zu[has_up, :k] = -X[has_up]
    Zl[has_lo, :k] = -X[has_lo]
    Zu[rows[has_up], k + cat[has_up]] = 1.0
    Zl[rows[has_lo], k + cat[has_lo] - 1] = 1.0

    def pieces(theta):
        xb = X @ theta[:k]
        cuts = np.concatenate([[-np.inf], theta[k:], [np.inf]])
        u, l = cuts[cat + 1] - xb, cuts[cat] - xb
        if np.any(np.diff(theta[k:]) <= 0):
            return -np.inf, None, None, None, None
        # P = Phi(u) - Phi(l), computed in the tail where it is accurate
        flip = l > 0
        p = np.where(flip, ndtr(-l) - ndtr(-u), ndtr(u) - ndtr(l))
        fu = np.where(has_up, _phi(np.where(has_up, u, 0.0)), 0.0)
        fl = np.where(has_lo, _phi(np.where(has_lo, l, 0.0)), 0.0)
        uu, ll_ = np.where(has_up, u, 0.0), np.where(has_lo, l, 0.0)
        return float(wi @ np.log(p)), fu / p, fl / p, uu, ll_

    def objective(theta):
        value, au, al, u, l = pieces(theta)
        if not np.isfinite(value):
            return value, None, None
        G = Zu * au[:, None] - Zl * al[:, None]                          # score of each observation
        # minus the Hessian: sum w [ G G' + u au Zu Zu' - l al Zl Zl' ]   (phi'(t) = -t phi(t))
        neg_hess = ((G * wi[:, None]).T @ G + (Zu * (wi * u * au)[:, None]).T @ Zu
                    - (Zl * (wi * l * al)[:, None]).T @ Zl)
        return value, G.T @ wi, neg_hess

    if start is None:
        share = np.cumsum(np.bincount(cat, weights=wi))[:-1] / wi.sum()
        from scipy.stats import norm
        theta0 = np.concatenate([np.zeros(k), norm.ppf(share)])
    else:
        theta0 = np.array(start, dtype=float)
    theta, value, it, converged = _newton(objective, theta0, tol, max_iter)
    cov = None
    if robust:
        _, au, al, u, l = pieces(theta)
        G = Zu * au[:, None] - Zl * al[:, None]
        neg_hess = ((G * wi[:, None]).T @ G + (Zu * (wi * u * au)[:, None]).T @ Zu
                    - (Zl * (wi * l * al)[:, None]).T @ Zl)
        cov = _sandwich(neg_hess, G * wi[:, None], n)
    return ModelResult(theta, value * scale, it, converged, cov)


def fit_hetprobit(y, X, Z, w, start=None, tol=1e-10, max_iter=200, robust=True):
    """Heteroskedastic probit: P(y = 1) = Phi(xb / exp(zg)), the model of Stata's hetprobit (the error
    standard deviation is exp(zg); Z has no constant). Returns the k coefficients b followed by the q
    coefficients g. Newton steps with the exact Hessian; where it is not negative definite a ridge is added.
    Default start: the probit, with g = 0."""
    y, X, w = (np.asarray(a, dtype=float) for a in (y, X, w))
    Z = np.asarray(Z, dtype=float).reshape(len(y), -1)
    n, k = X.shape
    scale = w.sum() / n
    wi = w / scale
    q = 2.0 * y - 1.0

    def pieces(theta):
        s = np.exp(-(Z @ theta[k:]))
        t = (X @ theta[:k]) * s
        lam = q * _mills(q * t)
        D = np.column_stack([X * s[:, None], -Z * t[:, None]])          # derivative of the index t
        return float(wi @ log_ndtr(q * t)), lam, t, s, D

    def neg_hessian(lam, t, s, D):
        c = lam * (lam + t)
        H = (D * (wi * c)[:, None]).T @ D
        Xs = X * s[:, None]
        cross = (Xs * (wi * lam)[:, None]).T @ Z                         # second derivatives of t
        H[:k, k:] += cross
        H[k:, :k] += cross.T
        H[k:, k:] -= (Z * (wi * lam * t)[:, None]).T @ Z
        return H

    if start is None:
        from probit import fit_probit
        theta = np.concatenate([fit_probit(y, X, w).coef, np.zeros(Z.shape[1])])
    else:
        theta = np.array(start, dtype=float)
    value, lam, t, s, D = pieces(theta)
    converged, it = False, 0
    for it in range(1, max_iter + 1):
        grad = D.T @ (wi * lam)
        H = neg_hessian(lam, t, s, D)
        ridge = 0.0
        while True:
            try:
                step = cho_solve(cho_factor(H + ridge * np.eye(len(theta)), check_finite=False), grad, check_finite=False)
                break
            except np.linalg.LinAlgError:
                ridge = max(10 * ridge, 1e-6 * np.trace(H) / len(theta))
        decrement = float(grad @ step)
        f = 1.0
        while True:
            new = pieces(theta + f * step)
            if (np.isfinite(new[0]) and new[0] >= value - 1e-12 * abs(value)) or f < 1e-8:
                break
            f *= 0.5
        theta = theta + f * step
        value, lam, t, s, D = new
        if decrement < tol and f == 1.0 and ridge == 0.0:
            converged = True
            break
    cov = None
    if robust:
        cov = _sandwich(neg_hessian(lam, t, s, D), D * (wi * lam)[:, None], n)
    return ModelResult(theta, value * scale, it, converged, cov)


def average_marginal_effect(coef, cov, X, w, j=0):
    """Average marginal effect of the continuous regressor in column j of X on Phi(xb), and its
    delta-method standard error with the regressors held fixed (Stata: margins, dydx(x_j) after probit
    or fracreg probit with pweights):  AME = b_j * mean_w phi(xb)."""
    coef, X, w = (np.asarray(a, dtype=float) for a in (coef, X, w))
    xb = X @ coef[:X.shape[1]]
    f = _phi(xb)
    mean_f = float(w @ f) / w.sum()
    jac = coef[j] * (X.T @ (w * (-xb) * f)) / w.sum()
    jac[j] += mean_f
    k = len(jac)
    return coef[j] * mean_f, float(np.sqrt(jac @ np.asarray(cov)[:k, :k] @ jac))
