"""rubin_scalar reproduces a worked example done by hand."""
import pytest

from rubin import rubin_scalar


def test_hand_example():
    # estimates 1..5, each with variance 1: mean 3, within 1, between 2.5,
    # total = 1 + (1 + 1/5) * 2.5 = 4, se = 2; r = 3, df = 4 * (1 + 1/3)^2 = 64/9
    c = rubin_scalar([1, 2, 3, 4, 5], [1, 1, 1, 1, 1])
    assert c.b == 3 and c.within == 1 and c.between == 2.5
    assert c.se == pytest.approx(2.0)
    assert c.df == pytest.approx(64 / 9)


def test_wald_one_restriction_is_the_t_test_squared():
    import numpy as np
    from rubin import rubin_wald
    w = rubin_wald(np.array([[1.0], [2.0], [3.0], [4.0], [5.0]]), np.ones((5, 1, 1)))
    assert w.stat == pytest.approx(2.25) and w.df == pytest.approx(64 / 9) and w.k == 1


def test_wald_hand_example_two_restrictions():
    # (1,0), ..., (5,0), identity covariance in each implicate: Qbar = (3,0), Ubar = I,
    # between = diag(2.5, 0), r1 = 1.2 * 2.5 / 2 = 1.5, D1 = 9 / (2 * 2.5) = 1.8;
    # t = 2 * 4 = 8 > 4, so df = 4 + 4 * (1 + 0.75 / 1.5)^2 = 13. Same example as tests/stata/test_rubin.do.
    import numpy as np
    from scipy.stats import f
    from rubin import rubin_wald
    q = np.array([[1.0, 0], [2, 0], [3, 0], [4, 0], [5, 0]])
    w = rubin_wald(q, np.tile(np.eye(2), (5, 1, 1)))
    assert w.stat == pytest.approx(1.8) and w.df == pytest.approx(13) and w.r1 == pytest.approx(1.5)
    assert w.p == pytest.approx(f.sf(1.8, 2, 13))


def test_interval_uses_rubin_degrees_of_freedom():
    from scipy.stats import t
    from rubin import rubin_interval
    lo, hi = rubin_interval(rubin_scalar([1, 2, 3, 4, 5], [1, 1, 1, 1, 1]))
    assert hi - 3 == pytest.approx(2 * t.ppf(0.975, 64 / 9)) and 3 - lo == pytest.approx(hi - 3)
