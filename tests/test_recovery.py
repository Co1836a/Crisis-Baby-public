"""Parameter recovery: simulate participation with known beta and lambda and estimate them back
with the grid search (plan Section 10.5). The same machinery is the Step 1.9 power simulation."""
import numpy as np
import pandas as pd
import pytest

from experience import SHIFT, experience_table, lambda_grid, lambda_index
from lambda_grid import best_lambda, profile_lambda
from conftest import DERIVED

TRUE_BETA, TRUE_LAMBDA = 8.0, 1.2


def test_recovers_beta_and_lambda(cfg):
    path = DERIVED / "returns_annual.dta"
    if not path.exists():
        pytest.skip("returns_annual.dta not built")
    r = pd.read_stata(path).dropna(subset=["real_return"])
    returns = pd.Series(r.real_return.to_numpy(float), index=r.year.astype(int))
    grid = lambda_grid(cfg)
    ages = np.arange(cfg["age_min"], cfg["age_max"] + 1)
    table = experience_table(returns, cfg["waves"], ages, grid, SHIFT[cfg["return_timing"]])

    rng = np.random.default_rng(cfg["base_seed"] + 2)
    n = 150_000
    cell = rng.integers(0, len(table), size=n)
    A = table[[f"A_{j}" for j in range(len(grid))]].to_numpy()[cell]
    age = table.age.to_numpy()[cell]
    year = table.year.to_numpy()[cell]
    x = rng.normal(size=n)
    age_c = (age - 50) / 10
    year_d = (year[:, None] == np.array(cfg["waves"][1:])[None, :]).astype(float)
    X_base = np.column_stack([x, age_c, age_c ** 2, year_d, np.ones(n)])
    gamma = np.concatenate([[0.4, 0.3, -0.1], np.linspace(-0.2, 0.2, year_d.shape[1]), [-0.5]])
    j_true = lambda_index(TRUE_LAMBDA, cfg)
    y = (TRUE_BETA * A[:, j_true] + X_base @ gamma + rng.normal(size=n) > 0).astype(float)

    prof = profile_lambda(y, X_base, A, np.ones(n))
    j_hat, lam_hat = best_lambda(prof.loglik, grid)
    lr_at_truth = 2 * (prof.loglik[j_hat] - prof.loglik[j_true])
    assert lr_at_truth < 3.84                         # truth inside the 95% confidence set
    assert abs(lam_hat - TRUE_LAMBDA) <= 1.0
    assert abs(prof.beta[j_true] - TRUE_BETA) < 1.5   # sampling sd of beta here is about 0.4
    assert prof.iterations[1:].mean() < prof.iterations[0]
