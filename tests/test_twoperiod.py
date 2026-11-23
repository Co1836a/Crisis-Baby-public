"""The two-period model of plan Step 2.1 (code/lib/twoperiod.py), on simulated data with a known truth.

The world of the plan's illustration: the experience effect is the same in both periods, and after 2008
something unrelated to experience shifts participation by age (automatic enrolment raising the young). With
one common age profile the two slopes are then biased; with period-specific profiles they are recovered.
"""
import numpy as np
import pandas as pd
import pytest

import twoperiod as tp
from probit import fit_probit

CFG = {"post_start": 2010, "age_min": 25, "age_max": 40, "lambda_min": 0, "lambda_step": 1, "lambda_n": 2}
WAVES = [1998, 2001, 2004, 2007, 2010, 2013, 2016, 2019]
BETA = 6.0


def simulate(shift, seed=5, n_cell=260):
    """Households by wave and age. A_0 and A_1 stand for the experienced return at two lambdas; A_1 is the
    true one. `shift`: size of the post-2008 change in the age profile (per year of age below 40)."""
    rng = np.random.default_rng(seed)
    ages = np.arange(CFG["age_min"], CFG["age_max"] + 1)
    cells = pd.DataFrame([(t, a) for t in WAVES for a in ages], columns=["year", "age"])
    post = (cells.year >= CFG["post_start"]).to_numpy(float)
    young = (CFG["age_max"] - cells.age.to_numpy(float)) / 10
    cells["A_1"] = 0.08 + 0.02 * rng.normal(size=len(cells)) - 0.03 * post * young      # the young lose after 2008
    cells["A_0"] = cells.A_1 + 0.02 * rng.normal(size=len(cells))
    d = cells.loc[cells.index.repeat(n_cell)].reset_index(drop=True)
    n = len(d)
    post, young = (d.year >= CFG["post_start"]).to_numpy(float), (CFG["age_max"] - d.age.to_numpy(float)) / 10
    for c in ("log_income", "log_liq"):
        d[c] = rng.normal(size=n)
    for c in ("educ_hs", "educ_somecol", "educ_college", "married_d", "race_white", "retired", "self_employed",
              "has_db_pension", "has_dc_pension"):
        d[c] = (rng.random(n) < 0.4).astype(float)
    d["kids"] = rng.integers(0, 3, n).astype(float)
    d["kids_sq"] = d.kids ** 2
    z = (BETA * d.A_1 - 0.6 + 0.3 * d.log_income + 0.2 * d.educ_college + 0.02 * (d.age - 30) + 0.05 * (d.year - 2004) / 3
         + shift * post * young)
    d["stock_participation"] = (z + rng.normal(size=n) > 0).astype(float)
    d["w"], d["implicate"] = 1.0, 1
    return d


def slopes(d, profile, lam=(1, 1)):
    X, names = tp.design(d, CFG, ["A_0", "A_1"], lam[0], lam[1], profile, "thesis")
    res = fit_probit(d.stock_participation.to_numpy(float), X, d.w.to_numpy(float), robust=True)
    assert res.converged and names[:2] == ["A_pre", "A_post"]
    return res.coef[:2], np.sqrt(np.diag(res.cov)[:2]), res.loglik


def test_design_columns():
    d = simulate(0.0, n_cell=3)
    for profile, extra in (("common", 0), ("tilt", 1), ("period", CFG["age_max"] - CFG["age_min"])):
        X, names = tp.design(d, CFG, ["A_0", "A_1"], 0, 1, profile, "thesis")
        Xc, nc = tp.design(d, CFG, ["A_0", "A_1"], 0, 1, "common", "thesis")
        assert X.shape[1] == Xc.shape[1] + extra == len(names)
    post = (d.year >= 2010).to_numpy()
    assert np.array_equal(X[:, 0], np.where(post, 0.0, d.A_0)) and np.array_equal(X[:, 1], np.where(post, d.A_1, 0.0))
    assert np.linalg.matrix_rank(X) == X.shape[1]                   # period dummies are not collinear with the years
    with pytest.raises(ValueError):
        tp.profile_terms(d, CFG, "other")


def test_without_a_shift_every_profile_recovers_the_slopes():
    d = simulate(0.0)
    for profile in tp.PROFILES:
        b, se, _ = slopes(d, profile)
        assert np.all(np.abs(b - BETA) < 3 * se), profile


def test_a_shift_in_the_age_profile_biases_the_common_profile_only():
    d = simulate(0.8)
    b_common, se_common, ll_common = slopes(d, "common")
    b_period, se_period, ll_period = slopes(d, "period")
    b_tilt, se_tilt, _ = slopes(d, "tilt")
    assert np.all(np.abs(b_period - BETA) < 3 * se_period)          # period-specific profiles: recovered
    assert np.all(np.abs(b_tilt - BETA) < 3 * se_tilt)              # the shift is linear in age: the tilt absorbs it
    assert abs(b_common[1] - BETA) > 4 * se_common[1]               # common profile: the post-2008 slope is off
    assert b_common[1] < BETA                                       # downwards: the young gain as their A falls
    assert se_period[1] > se_common[1]                              # the price: a larger standard error
    assert ll_period > ll_common + 20


def test_search_finds_the_true_pair_and_reuses_the_cache():
    d = simulate(0.0)
    d["implicate"] = np.arange(len(d)) % 5 + 1                      # five parts stand in for the five implicates
    log, again, cache = [], [], {}
    lam_pre, lam_post, searches = tp.search_two(d, CFG, ["A_0", "A_1"], "common", "thesis", start=(0, 0), cache=cache,
                                                log=log.append)
    assert (lam_pre, lam_post) == (1.0, 1.0) and len(log) == len(cache) >= 2
    ll, b_pre, b_post = searches[("post", 1.0)]
    assert ll.shape == b_pre.shape == b_post.shape == (5, 2)
    assert tp.search_two(d, CFG, ["A_0", "A_1"], "common", "thesis", start=(0, 0), cache=cache, log=again.append)[:2] == (1.0, 1.0)
    assert again == []                                               # nothing is searched twice
    d1 = d[d.implicate == 1]
    X, _ = tp.design(d1, CFG, ["A_0", "A_1"], 1, 1, "common", "thesis")
    direct = fit_probit(d1.stock_participation.to_numpy(float), X, d1.w.to_numpy(float))
    assert ll[0, 1] == pytest.approx(direct.loglik, abs=1e-8)        # the grid search agrees with a cold fit
    assert b_post[0, 1] == pytest.approx(direct.coef[1], abs=1e-8)
