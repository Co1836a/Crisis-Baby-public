"""Household bootstrap by weights: same estimates as copying rows; seeds independent of cores."""
import numpy as np
import pytest

from bootstrap import Households, copied_rows, household_counts, row_counts, run_draws
from experience import lambda_index
from probit import fit_probit


def _toy_households():
    year = np.repeat([1989, 1992, 1995], [40, 30, 20])
    yy1 = np.concatenate([np.arange(1, 41), np.arange(1, 31), np.arange(1, 21)])
    return Households(np.repeat(year, 5), np.repeat(yy1, 5))      # five implicates per household


def test_counts_keep_each_wave_size(cfg):
    hh = _toy_households()
    c = household_counts(hh, 1, cfg["base_seed"])
    for wave, size in ((1989, 40), (1992, 30), (1995, 20)):
        assert c[hh.stratum == wave].sum() == size


def test_all_implicates_get_the_same_count(cfg):
    hh = _toy_households()
    rc = row_counts(hh, household_counts(hh, 3, cfg["base_seed"])).reshape(-1, 5)
    assert (rc == rc[:, :1]).all()


def _counts_for(draw, seed):
    return household_counts(_toy_households(), draw, seed).tolist()


def test_draws_depend_only_on_seed_and_draw_number(cfg):
    from functools import partial
    f = partial(_counts_for, seed=cfg["base_seed"])
    serial = run_draws(f, range(1, 7), n_jobs=1)
    parallel = run_draws(f, range(1, 7), n_jobs=2)
    reversed_order = run_draws(f, range(6, 0, -1), n_jobs=1)[::-1]
    assert serial == parallel == reversed_order
    assert serial[0] != serial[1]


def test_weighted_draw_equals_copied_rows(cfg, analysis, pooled_imp1):
    """One bootstrap draw on the pooled sample, implicate 1, lambda 1: weighting by counts gives the
    same coefficients and log-likelihood as physically copying the picked households."""
    y, Xb, w, A = pooled_imp1
    d = analysis[analysis.implicate == 1]
    hh = Households(d.year.to_numpy(), d.yy1.to_numpy())
    counts = household_counts(hh, 1, cfg["base_seed"])
    rc = row_counts(hh, counts)
    X = np.column_stack([A[:, lambda_index(1.0, cfg)], Xb])
    keep = rc > 0
    by_weight = fit_probit(y[keep], X[keep], (w * rc)[keep])
    rows = copied_rows(hh, counts)
    by_copy = fit_probit(y[rows], X[rows], w[rows])
    assert len(rows) == len(y)
    np.testing.assert_allclose(by_weight.coef, by_copy.coef, atol=1e-8)
    assert by_weight.loglik == pytest.approx(by_copy.loglik, rel=1e-12)
