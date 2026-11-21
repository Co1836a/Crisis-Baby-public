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
