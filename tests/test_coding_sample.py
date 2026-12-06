"""coding_sample/experience_effects.py is an excerpt of code/lib: every function must give exactly what the package's
own version gives, so that the excerpt never drifts from the code that produced the paper. And the example on
simulated data must recover the known lambda and coefficient."""
import importlib.util
import sys
from pathlib import Path

import numpy as np
import pandas as pd
import pytest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "code" / "lib"))
sys.path.insert(0, str(ROOT / "coding_sample"))

import experience as lib_experience  # noqa: E402
import lambda_grid as lib_grid  # noqa: E402
import probit as lib_probit  # noqa: E402
import replicate as lib_replicate  # noqa: E402
import rubin as lib_rubin  # noqa: E402

spec = importlib.util.spec_from_file_location("ee", ROOT / "coding_sample" / "experience_effects.py")
ee = importlib.util.module_from_spec(spec)
spec.loader.exec_module(ee)


@pytest.fixture(scope="module")
def data():
    rng = np.random.default_rng(3)
    returns = pd.Series(rng.normal(0.07, 0.18, 150), index=np.arange(1871, 2021))
    n = 1500
    year = rng.choice([1998, 2007, 2016], n)
    age = rng.integers(25, 76, n)
    lambdas = np.array([0.0, 1.0, 2.0])
    A = np.array([[lib_experience.experience(returns, a, t, lam, 0) for lam in lambdas] for a, t in zip(age, year)])
    X = np.column_stack([np.ones(n), (age - 50) / 10, rng.normal(size=n)])
    y = (8 * (A[:, 1] - A[:, 1].mean()) + X @ np.array([0.1, 0.2, 0.5]) + rng.normal(size=n) > 0).astype(float)
    w = np.exp(rng.normal(0, 0.5, n))
    W = w[:, None] * rng.poisson(1.0, (n, 20))
    return dict(returns=returns, year=year, age=age, lambdas=lambdas, A=A, X=X, y=y, w=w, W=W, rng=rng)


def test_experience_is_the_package_s(data):
    for lam in (-1.0, 0.0, 1.3, 5.0):
        assert np.array_equal(ee.history_weights(40, lam), lib_experience.history_weights(40, lam))
        assert ee.experience(data["returns"], 40, 2007, lam) == lib_experience.experience(data["returns"], 40, 2007,
                                                                                          lam, 0)
    a = ee.experience_table(data["returns"], [2007, 2010], [25, 60], [0.0, 2.0])
    b = lib_experience.experience_table(data["returns"], [2007, 2010], [25, 60], [0.0, 2.0], 0)
    pd.testing.assert_frame_equal(a, b)


def test_probit_is_the_package_s(data):
    X = np.column_stack([data["A"][:, 1], data["X"]])
    for kwargs in ({}, {"robust": True}, {"cluster": data["year"]}):
        a = ee.fit_probit(data["y"], X, data["w"], **kwargs)
        b = lib_probit.fit_probit(data["y"], X, data["w"], **kwargs)
        assert np.array_equal(a.coef, b.coef) and a.loglik == b.loglik and a.iterations == b.iterations
        assert (a.cov is None and b.cov is None) or np.array_equal(a.cov, b.cov)


def test_profile_is_the_package_s(data):
    a = ee.profile_lambda(data["y"], data["X"], data["A"], data["w"])
    b = lib_grid.profile_lambda(data["y"], data["X"], data["A"], data["w"])
    for field in ("loglik", "beta", "coef", "iterations"):
        assert np.array_equal(getattr(a, field), getattr(b, field))
    assert ee.choose_lambda(a.loglik[None, :], data["lambdas"]) == lib_grid.best_lambda(b.loglik, data["lambdas"])


def test_lambda_set():
    lambdas = np.round(np.arange(-1, 1.01, 0.5), 10)                  # -1, -0.5, 0, 0.5, 1
    ll = np.array([[-10.0, -1.0, 0.0, -5.0, -2.5]] * 5)               # five implicates alike: the mean is the row
    assert ee.lambda_set(ll, lambdas) == [(-0.5, 0.0)]
    ll[:, 4] = -0.5
    assert ee.lambda_set(ll, lambdas) == [(-0.5, 0.0), (1.0, 1.0)]    # two separate pieces
    assert ee.choose_lambda(np.array([[0.0, 1.0, 1.0]]), lambdas[:3]) == (1, -0.5)   # ties: the smaller lambda


def test_rubin_is_the_package_s(data):
    rng = data["rng"]
    b, v = rng.normal(5, 0.3, 5), rng.uniform(0.5, 1.5, 5)
    assert ee.rubin_scalar(b, v) == lib_rubin.rubin_scalar(b, v)
    assert ee.rubin_interval(ee.rubin_scalar(b, v)) == lib_rubin.rubin_interval(lib_rubin.rubin_scalar(b, v))
    q = rng.normal(size=(5, 2))
    u = np.stack([np.eye(2) * s for s in rng.uniform(0.5, 1.5, 5)])
    a, c = ee.rubin_wald(q, u), lib_rubin.rubin_wald(q, u)
    assert (a.stat, a.k, a.df, a.p, a.r1) == (c.stat, c.k, c.df, c.p, c.r1)
    k1 = ee.rubin_wald(b[:, None], v[:, None, None])                   # one restriction: Rubin's t test, squared
    assert k1.stat == pytest.approx(b.mean() ** 2 / ee.rubin_scalar(b, v).se ** 2)


def test_replicates_are_the_package_s(data):
    X = np.column_stack([data["A"][:, 1], data["X"]])
    start = ee.fit_probit(data["y"], X, data["w"]).coef
    a = ee.fit_replicates(data["y"], X, data["W"], start)
    b = lib_replicate.fit_replicates(data["y"], X, data["W"], start)
    assert np.array_equal(a, b)
    assert ee.combine([1.0, 1.2, 0.9, 1.1, 1.0], a) == lib_replicate.combine([1.0, 1.2, 0.9, 1.1, 1.0], b)


def test_example_recovers_the_truth():
    example = importlib.import_module("example")
    est = example.estimate(*example.simulate(20261121, households_per_wave=1500, waves=np.arange(1989, 2020, 3),
                                             replicates=100), example.GRID)
    assert any(a <= example.TRUE_LAMBDA + 1e-9 and example.TRUE_LAMBDA - 1e-9 <= b for a, b in est.lambda_set)
    lo, hi = est.interval_rep
    assert lo <= example.TRUE_BETA <= hi
    assert 0.5 < est.se_rep / est.se_model < 2                         # replicate and model s.e. of one size
