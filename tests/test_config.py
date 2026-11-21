"""Profiles (config/config.do, code/lib/config.py) and lambda picked by value (experience.lambda_index)."""
import pytest

from config import ROOT, load_config, load_profile
from experience import lambda_grid, lambda_index


def test_main_profile_is_config_as_it_stands():
    cfg, main = load_config(), load_profile("main")
    for key, value in cfg.items():
        assert main[key] == value
    assert main["derived"] == ROOT / "data" / "derived"


def test_thesis_profile_sets_every_switch_to_the_thesis_value():
    thesis = load_profile("thesis")
    switches = str(thesis["profile_switches"]).split()
    assert thesis["extract_vintage"] == "extract_2022usd"
    for key in switches:
        if key != "extract_vintage":
            assert thesis[key] == "thesis"
    assert thesis["derived"] == ROOT / "data" / "derived" / "profiles" / "thesis"


def test_unknown_profile_is_refused():
    with pytest.raises(KeyError):
        load_profile("no_such_profile")


def test_thesis_lambdas_are_found_by_value_on_any_grid():
    """Widening the grid to -1 (Step 1.3) moves every column by ten places; the values still resolve."""
    cfg = load_config()
    thesis = {name: cfg[f"thesis_lambda_{name}"] for name in ("pooled", "pre", "post")}
    assert thesis == {"pooled": 1.0, "pre": 1.2, "post": 0.0}
    narrow = dict(cfg, lambda_min=0, lambda_step=0.1, lambda_n=51)
    wide = dict(cfg, lambda_min=-1, lambda_step=0.1, lambda_n=61)
    assert [lambda_index(v, narrow) for v in thesis.values()] == [10, 12, 0]
    assert [lambda_index(v, wide) for v in thesis.values()] == [20, 22, 10]
    for grid_cfg in (narrow, wide):
        for value in thesis.values():
            assert lambda_grid(grid_cfg)[lambda_index(value, grid_cfg)] == pytest.approx(value, abs=1e-12)
    with pytest.raises(ValueError):
        lambda_index(-0.5, narrow)
