"""Replicate weights and survey-design standard errors (code/lib/replicate.py, plan Step 1.4)."""
import numpy as np
import pandas as pd
import pytest

import replicate
from probit import fit_probit
from rubin import rubin_scalar


def write_wave(folder, name, ids, wt, mm, upper=False, household="yy1"):
    d = pd.DataFrame({household: ids, "y1": ids * 10 + 1})
    for r in range(wt.shape[1]):
        d[f"wt1b{r + 1}"], d[f"mm{r + 1}"] = wt[:, r], mm[:, r]
    if upper:
        d.columns = [c.upper() for c in d.columns]
    d.to_stata(folder / name, write_index=False)


def test_file_names_follow_the_archive():
    assert replicate.replicate_file(2001).name == "scf2001rw1s.dta"
    assert replicate.replicate_file(1989).name == "p89_rw1.dta"
    assert replicate.replicate_file(2019).name == "p19_rw1.dta"


def test_weights_are_weight_times_multiplicity_and_rows_follow_the_input(tmp_path):
    wt = np.array([[2.0, np.nan], [3.0, 4.0], [np.nan, 5.0]])
    mm = np.array([[1.0, np.nan], [2.0, 1.0], [np.nan, 3.0]])
    write_wave(tmp_path, "p89_rw1.dta", np.array([7, 8, 9]), wt, mm, upper=True, household="xx1")
    write_wave(tmp_path, "scf2001rw1s.dta", np.array([5, 6, 7]), wt, mm)
    year = np.array([2001, 1989, 1989, 2001])
    yy1 = np.array([7, 9, 7, 5])                                   # 2001 and 1989 share an identifier
    W = replicate.load_replicate_weights(year, yy1, tmp_path)
    expected = np.array([[0.0, 15.0], [0.0, 15.0], [2.0, 0.0], [2.0, 0.0]])
    assert W.dtype == np.float32 and np.array_equal(W, expected)
    with pytest.raises(KeyError):
        replicate.load_replicate_weights(np.array([1989]), np.array([10]), tmp_path)


def test_variance_and_combination():
    reps = np.array([1.0, 2.0, 4.0, 7.0])
    assert replicate.replicate_variance(reps) == pytest.approx(np.sum((reps - 3.5) ** 2) / 3)
    full = np.array([10.0, 10.5, 9.5, 10.2, 9.8])
    c = replicate.combine(full, reps)
    v = replicate.replicate_variance(reps)
    assert c.b == pytest.approx(full.mean())
    assert c.se ** 2 == pytest.approx(v + 1.2 * full.var(ddof=1))
    assert c == rubin_scalar(full, [v] * 5)                       # Rubin's rules with V_rep as the within part


def test_replicate_fits_do_not_depend_on_jobs_or_blocks():
    rng = np.random.default_rng(3)
    n = 1500
    X = np.column_stack([rng.normal(size=(n, 2)), np.ones(n)])
    y = (X @ [0.8, -0.5, 0.2] + rng.normal(size=n) > 0).astype(float)
    W = (rng.multinomial(n, np.full(n, 1 / n), size=6).T * 2.5).astype(np.float32)
    start = fit_probit(y, X, np.full(n, 2.5)).coef
    a = replicate.fit_replicates(y, X, W, start, jobs=1, block=4)
    b = replicate.fit_replicates(y, X, W, start, jobs=2, block=2)
    assert np.allclose(a, b, atol=1e-12)
    keep = W[:, 2] > 0                                            # replicate 3 by hand, on its drawn rows
    assert a[2] == pytest.approx(fit_probit(y[keep], X[keep], W[keep, 2].astype(float)).coef[0], abs=1e-10)


def test_real_files_sum_to_the_population_in_every_replicate():
    path = replicate.replicate_file(2019)
    if not path.exists():
        pytest.skip("replicate-weight files not downloaded")
    ids, W = replicate.read_wave(2019)
    totals = W.astype(np.float64).sum(axis=0)
    assert W.shape[1] == 999 and len(ids) == 5777
    assert totals.max() / totals.min() - 1 < 1e-3                 # the same population in every replicate
                                                                  # (2019: within 0.02%; WT1B alone is 30% lower)
    assert 1.2e8 < totals.mean() < 1.4e8                          # households in the US, 2019


def _mean_index(coef, X, w):
    """A statistic of a replicate fit for the test below: the coefficient and the weighted mean of xb."""
    return np.array([coef[0], float(w @ (X @ coef)) / w.sum()])


def test_replicate_fits_return_several_columns_or_a_statistic():
    rng = np.random.default_rng(4)
    n = 1200
    X = np.column_stack([rng.normal(size=(n, 2)), np.ones(n)])
    y = (X @ [0.8, -0.5, 0.2] + rng.normal(size=n) > 0).astype(float)
    W = (rng.multinomial(n, np.full(n, 1 / n), size=5).T * 2.5).astype(np.float32)
    start = fit_probit(y, X, np.full(n, 2.5)).coef
    one = [replicate.fit_replicates(y, X, W, start, column=c) for c in (0, 1)]
    both = replicate.fit_replicates(y, X, W, start, column=[0, 1])
    assert both.shape == (5, 2) and np.allclose(both, np.column_stack(one), atol=1e-12)
    s1 = replicate.fit_replicates(y, X, W, start, stat=_mean_index, jobs=1)
    s2 = replicate.fit_replicates(y, X, W, start, stat=_mean_index, jobs=2, block=2)
    assert s1.shape == (5, 2) and np.allclose(s1, s2, atol=1e-12) and np.allclose(s1[:, 0], one[0], atol=1e-12)
    keep = W[:, 3] > 0                                              # the statistic, recomputed by hand
    w = W[keep, 3].astype(float)
    b = fit_probit(y[keep], X[keep], w).coef
    assert s1[3, 1] == pytest.approx(float(w @ (X[keep] @ b)) / w.sum(), abs=1e-9)


def test_coef_and_ame_is_the_average_marginal_effect():
    from models import average_marginal_effect
    rng = np.random.default_rng(6)
    n = 800
    X = np.column_stack([rng.normal(size=(n, 2)), np.ones(n)])
    y = (X @ [0.8, -0.5, 0.2] + rng.normal(size=n) > 0).astype(float)
    w = rng.uniform(0.5, 3, n)
    res = fit_probit(y, X, w, robust=True)
    b, ame = replicate.coef_and_ame(res.coef, X, w)
    assert b == res.coef[0] and ame == pytest.approx(average_marginal_effect(res.coef, res.cov, X, w)[0], abs=1e-12)
