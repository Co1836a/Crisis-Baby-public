"""Experience effects in a survey with multiple imputation and replicate weights: the core of the estimation.

This file is an excerpt of the replication package of "Depression Babies After the Great Recession" (H. Chen,
2026), collected in one module so that it can be read and run on its own. It needs only numpy, scipy and pandas.
`example.py` runs it on simulated data with a known answer; `tests/test_coding_sample.py` checks that every
function here gives exactly the result of the package's own version.

The question. Malmendier and Nagel (2011) measure the stock returns a household head has lived through by

    A_it(lambda) = sum_{k=1}^{age-1} w_k(lambda) R_{t-k},     w_k(lambda) proportional to (age - k)^lambda,

and estimate a probit of stock-market participation on A_it(lambda), controls and year effects. lambda sets how
fast the weight on past years falls: 0 weights every year of life equally, larger values favour recent years.
The coefficient on A is only as well determined as lambda, because the spread of A across households, and so
the coefficient's units, change with lambda.

The steps, as in the package:
  1. experienced returns on a grid of lambda                   (package: code/lib/experience.py)
  2. a weighted probit by Newton's method, with warm starts      (code/lib/probit.py)
  3. the profile log-likelihood over the grid, the lambda with the highest log-likelihood summed over the five
     implicates, and the set of lambda within 1.92 of the best  (code/lib/lambda_grid.py, 10_lambda_search.py,
                                                                   13_lambda_rule.py)
  4. Rubin's rules across implicates, for one coefficient and for joint tests  (code/lib/rubin.py)
  5. standard errors from replicate weights: the variance of the estimates over the replicates on the first
     implicate, plus the imputation variance                     (code/lib/replicate.py)
  6. `estimate`, which chains 1 to 5 for one sample              (the order of code/02_analysis/10 to 17)

Left out of the excerpt: reading the SCF files, the Stata twin of every step, running the replicate fits in
parallel processes, the other estimators (ordered and fractional probit), and the bootstrap that repeats the
search for lambda in every draw.
"""
from typing import NamedTuple, Optional

import numpy as np
import pandas as pd
from scipy.linalg import cho_factor, cho_solve
from scipy.special import log_ndtr
from scipy.stats import f as f_dist, norm, t as t_dist

CUTOFF = 1.92      # half the 95% point of a chi-squared with one degree of freedom


# ---- 1. Experienced returns ------------------------------------------------------------------------------------
def history_weights(age, lam):
    """Weights on the returns k = 1, ..., age-1 years before the survey (most recent first); they sum to one."""
    k = np.arange(1, age)
    w = (age - k).astype(float) ** lam
    return w / w.sum()


def experience(returns, age, wave, lam, shift=0):
    """A for one age and survey year. `returns` is a Series of annual real returns indexed by calendar year, so
    the most recent year of a history surveyed in `wave` is wave - 1 (shift 0; the thesis used shift -1)."""
    k = np.arange(1, age)
    r = returns.reindex(wave - k + shift).to_numpy(dtype=float)
    if np.isnan(r).any():
        raise ValueError(f"return series does not cover the history of age {age} in {wave}")
    return float(history_weights(age, lam) @ r)


def experience_table(returns, waves, ages, lambdas, shift=0):
    """DataFrame with year, age and one column A_j per lambda_j (j = 0, 1, ...): the lookup that is merged onto
    the households by survey year and age."""
    rows = []
    for t in waves:
        for a in ages:
            rows.append([t, a] + [experience(returns, a, t, lam, shift) for lam in lambdas])
    return pd.DataFrame(rows, columns=["year", "age"] + [f"A_{j}" for j in range(len(lambdas))])


# ---- 2. Weighted probit ----------------------------------------------------------------------------------------
_LOG_SQRT_2PI = 0.5 * np.log(2 * np.pi)


class ProbitResult(NamedTuple):
    coef: np.ndarray            # k coefficients
    loglik: float               # weighted log-likelihood, on the caller's weight scale
    iterations: int             # Newton steps
    converged: bool
    cov: Optional[np.ndarray]   # robust (sandwich) covariance, or None


def _pieces(q, xb, w):
    """Log-likelihood and the signed inverse Mills ratio lam = q phi(z)/Phi(z), z = q xb (log_ndtr keeps the
    tails accurate where Phi underflows)."""
    z = q * xb
    logcdf = log_ndtr(z)
    lam = q * np.exp(-0.5 * z * z - _LOG_SQRT_2PI - logcdf)
    return float(w @ logcdf), lam


def fit_probit(y, X, w, start=None, tol=1e-10, max_iter=100, robust=False, cluster=None):
    """Maximise sum_i w_i log Phi(q_i x_i'b), q_i = 2 y_i - 1, by Newton's method with the exact Hessian.

    The probit log-likelihood is globally concave, so each Newton system is solved by Cholesky and the start
    changes only the number of steps, never the answer: along a grid of lambda each fit starts from the last
    one. Convergence is judged by the Newton decrement on weights rescaled to mean one. robust=True gives the
    sandwich covariance with Stata's n/(n-1) factor (`probit ... [pw=w], vce(robust)`); cluster=<group of each
    row> the clustered one with G/(G-1)."""
    y, X, w = (np.asarray(a, dtype=float) for a in (y, X, w))
    n = len(y)
    scale = w.sum() / n
    wi = w / scale
    q = 2.0 * y - 1.0
    b = np.zeros(X.shape[1]) if start is None else np.array(start, dtype=float)
    xb = X @ b
    ll, lam = _pieces(q, xb, wi)
    converged, it = False, 0
    for it in range(1, max_iter + 1):
        grad = X.T @ (wi * lam)
        h = wi * lam * (lam + xb)                                   # minus the second derivative per row
        Xs = X * np.sqrt(h)[:, None]
        step = cho_solve(cho_factor(Xs.T @ Xs, check_finite=False), grad, check_finite=False)
        decrement = float(grad @ step)
        t = 1.0
        while True:                                                 # halve a step that lowers the likelihood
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
        s = X * (wi * lam)[:, None]                                 # scores
        if cluster is None:
            cov = hinv @ (s.T @ s) @ hinv * n / (n - 1)
        else:
            groups = np.unique(np.asarray(cluster), return_inverse=True)[1]
            g = int(groups.max()) + 1
            S = np.zeros((g, X.shape[1]))
            np.add.at(S, groups, s)
            cov = hinv @ (S.T @ S) @ hinv * g / (g - 1)
    return ProbitResult(b, ll * scale, it, converged, cov)


# ---- 3. The search for lambda ----------------------------------------------------------------------------------
class Profile(NamedTuple):
    loglik: np.ndarray      # (L,) log-likelihood at each lambda
    beta: np.ndarray        # (L,) coefficient on A
    coef: np.ndarray        # (L, k) all coefficients, A first
    iterations: np.ndarray  # (L,) Newton steps


def profile_lambda(y, X_base, A, w, start=None, warm=True, tol=1e-10):
    """Refit the probit at every lambda of the grid, with A(lambda_j) (column j of A) as the first regressor and
    every other coefficient re-estimated. With warm=True each fit starts from the previous solution: A changes
    little between neighbouring grid points, so a fit needs two or three Newton steps instead of six or more."""
    n, L = A.shape
    X = np.empty((n, X_base.shape[1] + 1))
    X[:, 1:] = X_base
    ll, beta, its = np.empty(L), np.empty(L), np.empty(L, dtype=int)
    coef, previous = None, None
    for j in range(L):
        X[:, 0] = A[:, j]
        res = fit_probit(y, X, w, start=previous if warm and previous is not None else start, tol=tol)
        if not res.converged:
            raise RuntimeError(f"the fit did not converge at grid point {j}")
        if coef is None:
            coef = np.empty((L, len(res.coef)))
        ll[j], beta[j], its[j], coef[j] = res.loglik, res.coef[0], res.iterations, res.coef
        previous = res.coef
    return Profile(ll, beta, coef, its)


def choose_lambda(loglik_by_implicate, lambdas):
    """The rule of the paper: the grid point with the highest log-likelihood summed over the M implicates (ties:
    the smallest lambda). loglik_by_implicate is (M, L). Returns (index, lambda)."""
    j = int(np.nanargmax(np.asarray(loglik_by_implicate).sum(axis=0)))
    return j, float(lambdas[j])


def lambda_set(loglik_by_implicate, lambdas, cutoff=CUTOFF):
    """Grid points whose log-likelihood, as the mean over the implicates, is within `cutoff` of the best: the
    lambdas a likelihood-ratio test of one parameter would not reject at 5 per cent. The mean, not the sum, is
    used because the implicates are nearly the same data. With survey weights it is a rough guide, not an exact
    confidence set. Returns a list of (first, last) pieces: after 2008 the set has three separate pieces."""
    mean = np.asarray(loglik_by_implicate).mean(axis=0)
    inside = mean.max() - mean <= cutoff
    pieces, start = [], None
    for i, ok in enumerate(inside):
        if ok and start is None:
            start = lambdas[i]
        if start is not None and (not ok or i == len(lambdas) - 1):
            pieces.append((float(start), float(lambdas[i] if ok else lambdas[i - 1])))
            start = None
    return pieces


# ---- 4. Rubin's rules ------------------------------------------------------------------------------------------
class Combined(NamedTuple):
    b: float
    se: float
    within: float
    between: float
    df: float


def rubin_scalar(estimates, variances):
    """Rubin (1987): estimate = mean over the M implicates; T = mean within-implicate variance + (1 + 1/M) x the
    between-implicate variance; degrees of freedom (M-1)(1 + 1/r)^2 with r = (1 + 1/M) B / W."""
    b, v = np.asarray(estimates, dtype=float), np.asarray(variances, dtype=float)
    m = len(b)
    within, between = v.mean(), b.var(ddof=1)
    total = within + (1 + 1 / m) * between
    r = (1 + 1 / m) * between / within
    df = np.inf if r == 0 else (m - 1) * (1 + 1 / r) ** 2
    return Combined(float(b.mean()), float(np.sqrt(total)), float(within), float(between), float(df))


def rubin_interval(combined, level=0.95):
    """Confidence interval for a rubin_scalar result, from the t distribution with its degrees of freedom."""
    crit = norm.ppf(0.5 + level / 2) if not np.isfinite(combined.df) else t_dist.ppf(0.5 + level / 2, combined.df)
    return combined.b - crit * combined.se, combined.b + crit * combined.se


class WaldTest(NamedTuple):
    stat: float
    k: int
    df: float
    p: float
    r1: float


def rubin_wald(estimates, covariances, null=None):
    """Joint test of k restrictions across M implicates: the D1 statistic of Li, Raghunathan and Rubin (1991),

        D1 = (Qbar - Q0)' Ubar^{-1} (Qbar - Q0) / (k (1 + r1)),   r1 = (1 + 1/M) tr(B Ubar^{-1}) / k,

    compared with F(k, df), df as in Stata's `mi test`. estimates is M x k, covariances M x k x k. In the paper:
    are the coefficients on experienced gains and losses both zero; are the weights of a step function equal."""
    q = np.atleast_2d(np.asarray(estimates, dtype=float))
    m, k = q.shape
    u = np.asarray(covariances, dtype=float).reshape(m, k, k)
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
    p = float(f_dist.sf(stat, k, df if np.isfinite(df) else 1e12))
    return WaldTest(stat, k, float(df), p, float(r1))


# ---- 5. Replicate-weight standard errors -----------------------------------------------------------------------
def replicate_variance(estimates):
    """Sampling variance from the R replicate estimates: divisor R - 1, centred on their mean."""
    return float(np.var(np.asarray(estimates, dtype=float), ddof=1))


def combine(full_estimates, replicate_estimates):
    """The Federal Reserve's recipe for the SCF: sampling variance from the replicates on the first implicate,
    imputation variance across the M implicates, T = V_rep + (1 + 1/M) B. It is Rubin's rule with V_rep in place
    of the mean within-implicate variance, so it returns a Combined whose `within` is V_rep."""
    full = np.asarray(full_estimates, dtype=float)
    return rubin_scalar(full, np.full(len(full), replicate_variance(replicate_estimates)))


def fit_replicates(y, X, W, start, column=0):
    """Coefficient `column` with each replicate weight (the columns of W). Households with weight 0 are not in
    that replicate's sample and are left out; each fit starts from the full-sample fit. Returns (R,)."""
    y, X, W = np.asarray(y, float), np.asarray(X, float), np.asarray(W)
    out = np.empty(W.shape[1])
    for r in range(W.shape[1]):
        keep = W[:, r] > 0
        res = fit_probit(y[keep], X[keep], W[keep, r].astype(float), start=start)
        if not res.converged:
            raise RuntimeError(f"replicate {r + 1} did not converge")
        out[r] = res.coef[column]
    return out


# ---- 6. One sample, from the data to the reported numbers ------------------------------------------------------
class Estimate(NamedTuple):
    lambda_chosen: float
    lambda_set: list            # pieces (first, last) within CUTOFF of the best
    beta: float                 # mean over the implicates at the chosen lambda
    se_model: float             # Rubin's rules, robust variance within each implicate
    se_rep: float               # replicate weights on implicate 1 plus imputation variance (the paper's)
    interval_rep: tuple         # 95% interval from se_rep, lambda held at its chosen value
    loglik: np.ndarray          # (M, L) profile log-likelihood
    beta_profile: np.ndarray    # (M, L) coefficient on A at each lambda


def estimate(y, A_by_implicate, X_by_implicate, w, W_rep, lambdas):
    """The participation probit of the paper for one sample.

    y               (n,) outcome, the same household rows in every implicate
    A_by_implicate  (n, L) experienced returns on the grid (they depend on age and year only, so they are the
                    same in every implicate)
    X_by_implicate  list of M (n, k) control matrices (imputed controls differ between implicates)
    w               (n,) survey weights
    W_rep           (n, R) replicate weights for implicate 1
    lambdas         (L,) the grid

    lambda is chosen once, on all implicates together, and every number is then computed at that lambda; the
    standard errors hold it fixed. (The paper adds a bootstrap that repeats the search in every draw.) The weights
    are rescaled to mean one, so that log-likelihood gaps are on the scale of one dataset and the cut-off of
    lambda_set means what it says; the package rescales once, on the pooled sample, and uses the same weights in
    every subsample. The scale changes no coefficient."""
    w = np.asarray(w, dtype=float) / np.mean(w)
    profiles = [profile_lambda(y, Xm, A_by_implicate, w) for Xm in X_by_implicate]
    loglik = np.vstack([p.loglik for p in profiles])
    j, lam = choose_lambda(loglik, lambdas)
    fits = []
    for Xm, p in zip(X_by_implicate, profiles):
        X = np.column_stack([A_by_implicate[:, j], Xm])
        fits.append(fit_probit(y, X, w, start=p.coef[j], robust=True))
    b = [f.coef[0] for f in fits]
    model = rubin_scalar(b, [f.cov[0, 0] for f in fits])
    X1 = np.column_stack([A_by_implicate[:, j], X_by_implicate[0]])
    rep = combine(b, fit_replicates(y, X1, W_rep, start=fits[0].coef))
    return Estimate(lam, lambda_set(loglik, lambdas), model.b, model.se, rep.se, rubin_interval(rep),
                    loglik, np.vstack([p.beta for p in profiles]))
