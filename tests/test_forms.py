"""Step-function pieces of a return history (thesis Table 9), the alternative weighting forms (thesis
Table 10), the normalised weights, and the rule that picks lambda for a table."""
import numpy as np
import pandas as pd
import pytest

from estimate import add_weights
from experience import SHIFT, experience, form_grid, form_weights, forms_table, segment_means, segment_sizes
from lambda_rule import chosen_lambda


@pytest.fixture(scope="module")
def returns(cfg):
    path = cfg["derived"] / "returns_annual.dta"
    if not path.exists():
        pytest.skip("returns_annual.dta not built")
    r = pd.read_stata(path).dropna(subset=["real_return"])
    return pd.Series(r.real_return.to_numpy(float), index=r.year.astype(int))


def test_segment_sizes_cover_the_history_and_extras_go_to_recent_pieces():
    assert segment_sizes(24, 3) == [8, 8, 8]
    assert segment_sizes(25, 3) == [8, 8, 9]
    assert segment_sizes(26, 4) == [6, 6, 7, 7]
    for n in range(24, 75):
        for S in (2, 3, 4):
            sizes = segment_sizes(n, S)
            assert sum(sizes) == n and sizes == sorted(sizes) and max(sizes) - min(sizes) <= 1


def test_segment_means_average_back_to_the_plain_mean(cfg, returns):
    shift = SHIFT[cfg["return_timing"]]
    for age, wave in [(25, 1989), (50, 2007), (75, 2019)]:
        for S in (2, 3, 4):
            means, sizes = segment_means(returns, age, wave, S, shift), segment_sizes(age - 1, S)
            assert np.dot(means, sizes) / (age - 1) == pytest.approx(experience(returns, age, wave, 0.0, shift), abs=1e-14)


def test_most_recent_piece_holds_the_most_recent_year(cfg, returns):
    shift = SHIFT[cfg["return_timing"]]
    # age 3: two returns, two pieces of one year each; the second piece is the year just before the survey
    assert segment_means(returns, 3, 2010, 2, shift)[1] == pytest.approx(returns[2010 - 1 + shift])


def test_python_matches_stata_forms_file(cfg, returns):
    path = cfg["derived"] / "experience_forms.dta"
    if not path.exists():
        pytest.skip("experience_forms.dta not built; run run_all.do")
    stata = pd.read_stata(path).sort_values(["year", "age"]).reset_index(drop=True)
    specs = [int(s) for s in str(cfg["segment_specs"]).split()]
    grids = {form: form_grid(cfg, form) for form in ("exp", "hyp")}
    ours = forms_table(returns, sorted(stata.year.unique()), range(cfg["age_min"], cfg["age_max"] + 1), specs, grids,
                       SHIFT[cfg["return_timing"]])
    cols = [c for c in ours.columns if c not in ("year", "age")]
    assert len(cols) == sum(specs) + cfg["exp_n"] + cfg["hyp_n"]
    assert sorted(cols) == sorted(c for c in stata.columns if c not in ("year", "age"))
    np.testing.assert_allclose(ours[cols].to_numpy(), stata[cols].to_numpy(), atol=1e-12)


def test_all_forms_are_the_plain_average_at_parameter_zero(cfg, returns):
    shift = SHIFT[cfg["return_timing"]]
    for form in ("power", "exp", "hyp"):
        w = form_weights(40, form, 0.0)
        assert np.allclose(w, 1 / 39) and w.sum() == pytest.approx(1.0)
    t = forms_table(returns, [2007], [40], [], {"exp": [0.0, 0.1], "hyp": [0.0, 1.0]}, shift)
    plain = experience(returns, 40, 2007, 0.0, shift)
    assert t.exp_0[0] == pytest.approx(plain, abs=1e-14) and t.hyp_0[0] == pytest.approx(plain, abs=1e-14)
    for form, par in (("exp", 0.1), ("hyp", 1.0)):                # recent years weigh more
        assert np.all(np.diff(form_weights(40, form, par)) < 0)


def test_normalised_weights_match_stata(cfg):
    """wgt_norm in the build is the weight divided by its mean on the pooled sample of implicate 1."""
    path = cfg["derived"] / "scf_households.dta"
    try:
        d = pd.read_stata(path, columns=["y1", "wgt", "wgt_norm"])
    except (FileNotFoundError, ValueError):
        pytest.skip("scf_households.dta has no wgt_norm yet; run run_all.do")
    d["implicate"] = (d.y1 % 10).astype(int)
    d = add_weights(d)
    np.testing.assert_allclose(d.w.to_numpy(), d.wgt_norm.to_numpy(), rtol=1e-12)
    assert d.w[d.implicate == 1].mean() == pytest.approx(1.0, abs=1e-12)


def test_thesis_rule_returns_the_thesis_lambdas(cfg):
    thesis = dict(cfg, lambda_rule="thesis")
    assert chosen_lambda(thesis, "participation", "pre") == cfg["thesis_lambda_pre"]
    assert chosen_lambda(thesis, "retirement", "post") == cfg["thesis_lambda_account"]
    assert chosen_lambda(thesis, "risky_share", "pooled") == cfg["thesis_lambda_share"]
    with pytest.raises(ValueError):
        chosen_lambda(dict(cfg, lambda_rule="other"), "participation", "pooled")
