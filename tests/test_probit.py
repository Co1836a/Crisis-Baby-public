"""fit_probit: matches a packaged routine, matches Stata, and warm starts change nothing but speed."""
import numpy as np
import pandas as pd
import pytest

from analysis_data import normalise_weights, thesis_design
from experience import lambda_grid, lambda_index
from probit import fit_probit
from rubin import rubin_scalar


def test_matches_statsmodels_on_simulated_data(cfg):
    sm = pytest.importorskip("statsmodels.api")
    rng = np.random.default_rng(cfg["base_seed"])
    n = 4000
    X = np.column_stack([rng.normal(size=(n, 3)), np.ones(n)])
    y = (X @ np.array([0.5, -0.3, 0.2, 0.1]) + rng.normal(size=n) > 0).astype(float)
    w = rng.uniform(0.5, 3.0, size=n)
    ours = fit_probit(y, X, w)
    glm = sm.GLM(y, X, family=sm.families.Binomial(link=sm.families.links.Probit()), freq_weights=w).fit(tol=1e-12)
    assert ours.converged
    np.testing.assert_allclose(ours.coef, glm.params, atol=1e-7)
    assert ours.loglik == pytest.approx(glm.llf, abs=1e-6)


def test_matches_stata_gate0(thesis_cfg):
    """Same numbers as Stata's probit [pw=wgt], vce(robust) on the thesis profile (gate0_results.dta)."""
    from analysis_data import load_analysis
    path = thesis_cfg["derived"] / "gate0_results.dta"
    if not path.exists():
        pytest.skip("profiles/thesis/gate0_results.dta not built; run run_all.do")
    stata = pd.read_stata(path)
    index = {row["sample"]: lambda_index(row["lambda"], thesis_cfg) for _, row in stata.iterrows()}
    analysis = load_analysis([f"A_{j}" for j in sorted(set(index.values()))], thesis_cfg["educ_coding"],
                             path=thesis_cfg["derived"] / "scf_analysis.dta")
    post = analysis.year >= thesis_cfg["post_start"]
    masks = {"pooled": analysis.year > 0, "pre2008": ~post, "post2008": post}
    for _, row in stata.iterrows():
        j = index[row["sample"]]
        b, v = [], []
        for m in range(1, 6):
            d = analysis[(analysis.implicate == m) & masks[row["sample"]]]
            Xb, _, rows = thesis_design(d)
            X = np.column_stack([d[f"A_{j}"].to_numpy(float), Xb])
            res = fit_probit(d.stock_participation.to_numpy(float), X, d.wgt.to_numpy(float), robust=True)
            b.append(res.coef[0])
            v.append(res.cov[0, 0])
            if m == 1:
                assert len(d) == row["n_imp1"]
                assert res.coef[0] == pytest.approx(row["b_imp1"], abs=1e-5)
                assert res.loglik == pytest.approx(row["ll_imp1"], rel=1e-12)
        comb = rubin_scalar(b, v)
        assert comb.b == pytest.approx(row["b"], abs=1e-5)
        assert comb.se == pytest.approx(row["se"], abs=1e-5)


def test_warm_and_cold_starts_agree(cfg, pooled_imp1):
    """At five values of lambda, cold and warm fits give the same log-likelihood to six decimals
    (weights normalised to mean one, so the log-likelihood is on its natural scale)."""
    y, Xb, w, A = pooled_imp1
    w = normalise_weights(w)
    grid = lambda_grid(cfg)
    previous, warm = None, {}
    X = np.empty((len(y), Xb.shape[1] + 1))
    X[:, 1:] = Xb
    for j in range(len(grid)):                   # warm starts along the whole grid
        X[:, 0] = A[:, j]
        res = fit_probit(y, X, w, start=previous)
        previous = res.coef
        warm[j] = res
    for lam in (0.0, 1.0, 1.2, 2.5, 5.0):
        j = lambda_index(lam, cfg)
        X[:, 0] = A[:, j]
        cold = fit_probit(y, X, w)
        assert cold.converged and warm[j].converged
        assert round(cold.loglik, 6) == pytest.approx(round(warm[j].loglik, 6), abs=1.5e-6)
        np.testing.assert_allclose(cold.coef, warm[j].coef, atol=1e-6)
        if j > 0:                                # grid point 0 is itself a cold start
            assert warm[j].iterations < cold.iterations


def test_answer_does_not_depend_on_start(cfg):
    rng = np.random.default_rng(cfg["base_seed"] + 1)
    n = 3000
    X = np.column_stack([rng.normal(size=(n, 2)), np.ones(n)])
    y = (X @ np.array([1.0, -0.5, 0.3]) + rng.normal(size=n) > 0).astype(float)
    w = np.ones(n)
    a = fit_probit(y, X, w)
    b = fit_probit(y, X, w, start=np.array([3.0, 3.0, -3.0]))
    np.testing.assert_allclose(a.coef, b.coef, atol=1e-8)
