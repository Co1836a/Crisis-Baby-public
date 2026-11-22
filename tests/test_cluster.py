"""Clustered standard errors of the probit (plan Step 1.4, robustness: wave x five-year cohort)."""
import numpy as np
import pytest

from probit import fit_probit


@pytest.fixture(scope="module")
def data():
    rng = np.random.default_rng(11)
    n, g = 3000, 60
    group = rng.integers(0, g, n)
    X = np.column_stack([rng.normal(size=(n, 2)), np.ones(n)])
    shock = rng.normal(size=g)[group]                                    # errors correlated within groups
    y = (X @ [0.7, -0.3, 0.1] + 0.8 * shock + rng.normal(size=n) > 0).astype(float)
    return y, X, rng.uniform(0.5, 2.0, n), group


def test_one_row_per_cluster_is_the_robust_covariance(data):
    y, X, w, _ = data
    a = fit_probit(y, X, w, robust=True)
    b = fit_probit(y, X, w, cluster=np.arange(len(y)))
    assert np.allclose(a.coef, b.coef) and np.allclose(a.cov, b.cov, rtol=1e-12)


def test_clustered_covariance_by_hand(data):
    from scipy.stats import norm
    y, X, w, group = data
    res = fit_probit(y, X, w, cluster=group)
    xb, q = X @ res.coef, 2 * y - 1
    lam = q * norm.pdf(xb) / norm.cdf(q * xb)
    hess = (X * (w * lam * (lam + xb))[:, None]).T @ X
    scores = X * (w * lam)[:, None]
    meat = sum(np.outer(scores[group == k].sum(0), scores[group == k].sum(0)) for k in np.unique(group))
    G = len(np.unique(group))
    expected = np.linalg.inv(hess) @ meat @ np.linalg.inv(hess) * G / (G - 1)
    assert np.allclose(res.cov, expected, rtol=1e-8)
    robust = fit_probit(y, X, w, robust=True)
    assert np.sqrt(res.cov[0, 0]) > np.sqrt(robust.cov[0, 0])           # the group shock widens the interval
