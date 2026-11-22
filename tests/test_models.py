"""Known-truth tests of code/lib/models.py against statsmodels and against the probit (plan Steps 1.6, 1.7)."""
import numpy as np
import pytest
import statsmodels.api as sm

from models import average_marginal_effect, fit_fracprobit, fit_ols, fit_oprobit
from probit import fit_probit


@pytest.fixture(scope="module")
def data():
    rng = np.random.default_rng(1)
    n = 4000
    X = np.column_stack([rng.normal(size=(n, 3)), np.ones(n)])
    w = rng.uniform(0.2, 3.0, n)
    index = X @ np.array([0.6, -0.4, 0.2, 0.1])
    return X, w, index, rng


def test_ols_matches_statsmodels_wls_with_hc1(data):
    X, w, index, rng = data
    y = index + rng.normal(size=len(w)) * (1 + 0.5 * np.abs(X[:, 0]))
    res = fit_ols(y, X, w)
    ref = sm.WLS(y, X, weights=w).fit(cov_type="HC1")
    assert np.allclose(res.coef, ref.params, atol=1e-10)
    assert np.allclose(np.sqrt(np.diag(res.cov)), ref.bse, rtol=1e-8)
    e = y - X @ res.coef
    sigma2 = (w * e * e).sum() / w.sum()
    assert res.loglik == pytest.approx(-0.5 * w.sum() * (np.log(2 * np.pi * sigma2) + 1))


def test_fractional_probit_is_the_probit_on_binary_outcomes(data):
    X, w, index, rng = data
    y = (index + rng.normal(size=len(w)) > 0).astype(float)
    a, b = fit_fracprobit(y, X, w), fit_probit(y, X, w, robust=True)
    assert a.converged
    assert np.allclose(a.coef, b.coef, atol=1e-8)
    assert a.loglik == pytest.approx(b.loglik, abs=1e-8)
    assert np.allclose(a.cov, b.cov, rtol=1e-6)


def test_fractional_probit_matches_statsmodels_glm(data):
    X, w, index, rng = data
    from scipy.stats import norm
    y = np.clip(norm.cdf(index + 0.7 * rng.normal(size=len(w))), 0, 1)
    y[rng.random(len(w)) < 0.3] = 0.0                                   # a mass at zero, as in the risky share
    res = fit_fracprobit(y, X, w)
    ref = sm.GLM(y, X, family=sm.families.Binomial(sm.families.links.Probit()), freq_weights=w).fit(tol=1e-12, maxiter=200)
    assert res.converged
    assert np.allclose(res.coef, ref.params, atol=1e-7)


@pytest.mark.filterwarnings("ignore::statsmodels.tools.sm_exceptions.ConvergenceWarning")
def test_ordered_probit_matches_statsmodels(data):
    from statsmodels.miscmodels.ordinal_model import OrderedModel
    X, w, index, rng = data
    Xs = X[:, :3]                                                        # no constant
    latent = index + rng.normal(size=len(w))
    y = np.digitize(latent, [-0.5, 0.3, 1.1]) + 1.0                      # four ordered categories
    res = fit_oprobit(y, Xs, np.ones(len(y)))
    ref = OrderedModel(y, Xs, distr="probit").fit(method="bfgs", disp=False, gtol=1e-9, maxiter=500)
    cuts = ref.model.transform_threshold_params(ref.params)[1:-1]
    assert res.converged
    assert np.allclose(res.coef[:3], ref.params[:3], atol=1e-5)
    assert np.allclose(res.coef[3:], cuts, atol=1e-5)
    assert res.loglik == pytest.approx(ref.llf, abs=1e-6)


def test_ordered_probit_weights_equal_copied_rows(data):
    X, _, index, rng = data
    Xs = X[:800, :3]
    y = np.digitize(index[:800] + rng.normal(size=800), [-0.5, 0.3, 1.1]) + 1.0
    counts = rng.integers(1, 4, 800)
    a = fit_oprobit(y, Xs, counts.astype(float), robust=False)
    rep = np.repeat(np.arange(800), counts)
    b = fit_oprobit(y[rep], Xs[rep], np.ones(len(rep)), robust=False)
    assert np.allclose(a.coef, b.coef, atol=1e-8)
    assert a.loglik == pytest.approx(b.loglik, abs=1e-7)


def test_ordered_probit_recovers_the_truth_with_weights(data):
    """Three categories cut from a known latent index: slopes and cut points come back within sampling error."""
    X, w, index, rng = data
    latent = index + rng.normal(size=len(w))
    y3 = np.digitize(latent, [-0.2, 0.9]) + 1.0
    res = fit_oprobit(y3, X[:, :3], w)
    assert res.converged and np.all(np.diff(res.coef[3:]) > 0)
    assert np.allclose(res.coef[:3], [0.6, -0.4, 0.2], atol=0.08)       # the truth, within sampling error
    assert np.allclose(res.coef[3:], [-0.2 - 0.1, 0.9 - 0.1], atol=0.08)  # cut points less the constant 0.1


def test_average_marginal_effect_against_a_numerical_derivative(data):
    from scipy.stats import norm
    X, w, index, rng = data
    y = (index + rng.normal(size=len(w)) > 0).astype(float)
    fit = fit_probit(y, X, w, robust=True)
    ame, se = average_marginal_effect(fit.coef, fit.cov, X, w, j=0)
    h = 1e-5
    Xp, Xm = X.copy(), X.copy()
    Xp[:, 0] += h
    Xm[:, 0] -= h
    numeric = np.average((norm.cdf(Xp @ fit.coef) - norm.cdf(Xm @ fit.coef)) / (2 * h), weights=w)
    assert ame == pytest.approx(numeric, rel=1e-7)

    def f(b):
        return b[0] * np.average(norm.pdf(X @ b), weights=w)
    jac = np.array([(f(fit.coef + h * e) - f(fit.coef - h * e)) / (2 * h) for e in np.eye(4)])
    assert se == pytest.approx(np.sqrt(jac @ fit.cov @ jac), rel=1e-6)


def test_heteroskedastic_probit_recovers_coefficients_and_scale():
    from models import fit_hetprobit
    rng = np.random.default_rng(7)
    Xb = np.column_stack([rng.normal(size=(20000, 3)), np.ones(20000)])
    group = (np.arange(20000) % 2).astype(float)
    truth, omega = np.array([0.6, -0.4, 0.2, 0.1]), 0.5
    y = (Xb @ truth + np.exp(omega * group) * rng.normal(size=20000) > 0).astype(float)
    res = fit_hetprobit(y, Xb, group, np.ones(20000))
    assert res.converged
    assert np.allclose(res.coef[:4], truth, atol=0.06)
    assert res.coef[4] == pytest.approx(omega, abs=0.1)
    # An ordinary probit on the noisier group alone gives coefficients shrunk by exp(-omega)
    noisy = fit_probit(y[group == 1], Xb[group == 1], np.ones(int(group.sum())))
    assert noisy.coef[0] == pytest.approx(truth[0] * np.exp(-omega), abs=0.05)


def test_heteroskedastic_probit_gradient_and_nesting(data):
    from models import fit_hetprobit
    from scipy.special import log_ndtr
    X, w, index, rng = data
    z = (X[:, 1] > 0).astype(float)
    y = (index + np.exp(0.3 * z) * rng.normal(size=len(w)) > 0).astype(float)
    res = fit_hetprobit(y, X, z, w)
    assert res.converged
    assert res.loglik >= fit_probit(y, X, w).loglik - 1e-9                # the probit is the model with g = 0

    def loglik(theta):
        return float(w @ log_ndtr((2 * y - 1) * (X @ theta[:4]) * np.exp(-z * theta[4])))
    h = 1e-5
    grad = np.array([(loglik(res.coef + h * e) - loglik(res.coef - h * e)) / (2 * h) for e in np.eye(5)])
    assert np.allclose(grad, 0, atol=1e-4)                                # a stationary point of the likelihood
    assert res.loglik == pytest.approx(loglik(res.coef))
