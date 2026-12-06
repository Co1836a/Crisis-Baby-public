"""Experience weights: sum to one; lambda = 0 is the plain average; Python and Stata agree."""
import numpy as np
import pandas as pd
import pytest

from experience import SHIFT, experience, experience_table, history_weights, lambda_grid, lambda_index
from conftest import DERIVED


@pytest.fixture(scope="module")
def returns():
    path = DERIVED / "returns_annual.dta"
    if not path.exists():
        pytest.skip("returns_annual.dta not built")
    r = pd.read_stata(path).dropna(subset=["real_return"])
    return pd.Series(r.real_return.to_numpy(float), index=r.year.astype(int))


@pytest.mark.parametrize("lam", [-1.0, 0.0, 1.0, 1.2, 2.5, 5.0])
def test_weights_sum_to_one(cfg, lam):
    for age in range(cfg["age_min"], cfg["age_max"] + 1):
        w = history_weights(age, lam)
        assert len(w) == age - 1
        assert w.sum() == pytest.approx(1.0, abs=1e-12)
        assert (w > 0).all()


def test_recent_years_weigh_more_when_lambda_positive():
    w = history_weights(50, 1.2)
    assert np.all(np.diff(w) < 0)            # k = 1 (last year) first


def test_rows_are_labelled_by_calendar_year(cfg, returns):
    """Row y is the return of calendar year y: 2008 is the crash and 2009 the rebound (decision 121)."""
    crash = cfg["crisis_year"]
    assert returns[crash] < -0.30 and returns[crash + 1] > 0.20
    assert returns.index.min() == 1871                     # Shiller's first January is 1871


def test_most_recent_year_of_a_history(returns):
    """A household head aged 2 has one year of history: the year before the survey under calendar timing,
    two years before under the thesis timing."""
    for wave in (2007, 2010):
        assert experience(returns, 2, wave, 1.0, SHIFT["calendar"]) == returns[wave - 1]
        assert experience(returns, 2, wave, 1.0, SHIFT["thesis"]) == returns[wave - 2]
    assert SHIFT["calendar"] == 0                          # the code is the formula of the paper: R[t - k]


def test_lambda_zero_is_plain_average(cfg, returns):
    shift = SHIFT[cfg["return_timing"]]
    for wave in cfg["waves"]:
        for age in (25, 50, 75):
            plain = returns.reindex(wave - np.arange(1, age) + shift).mean()
            assert experience(returns, age, wave, 0.0, shift) == pytest.approx(plain, abs=1e-14)


def test_grid_index_round_trip(cfg):
    grid = lambda_grid(cfg)
    for j, lam in enumerate(grid):
        assert lambda_index(lam, cfg) == j
    with pytest.raises(ValueError):
        lambda_index(cfg["lambda_min"] + cfg["lambda_step"] / 2, cfg)


def test_python_matches_stata_lookup(cfg, returns):
    path = DERIVED / "experience_lookup.dta"
    if not path.exists():
        pytest.skip("experience_lookup.dta not built")
    stata = pd.read_stata(path)
    waves = sorted(stata.year.unique())
    ages = range(cfg["age_min"], cfg["age_max"] + 1)
    ours = experience_table(returns, waves, ages, lambda_grid(cfg), SHIFT[cfg["return_timing"]])
    stata = stata.sort_values(["year", "age"]).reset_index(drop=True)
    cols = [f"A_{j}" for j in range(cfg["lambda_n"])]
    np.testing.assert_allclose(ours[cols].to_numpy(), stata[cols].to_numpy(), atol=1e-12)
