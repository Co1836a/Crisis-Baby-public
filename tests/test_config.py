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


def test_each_bridge_step_changes_exactly_one_switch():
    """The bridge table attributes every difference to one cause (decision 37)."""
    cfg = load_config()
    switches = str(cfg["profile_switches"]).split()
    steps = str(cfg["bridge_steps"]).split()
    assert steps[0] == "thesis"
    assert set(str(cfg["bridge_run"]).split()) <= set(steps)
    profiles = [load_profile(step) for step in steps]
    for before, after in zip(profiles, profiles[1:]):
        changed = [key for key in switches if before[key] != after[key]]
        assert len(changed) == 1, f"{before['profile']} -> {after['profile']} changes {changed}"
    last = profiles[-1]
    assert all(last[key] != profiles[0][key] for key in switches)      # every switch has left its thesis value
    assert len(steps) == len(switches) + 1


def test_thesis_targets_cover_the_bridge_regressions():
    import pandas as pd
    targets = pd.read_csv(ROOT / "config" / "thesis_targets.csv")
    cfg = load_config()
    est = targets[targets.se.notna()]
    assert len(est) == 11
    for _, row in est.iterrows():
        key = {"participation": row["sample"], "risky_share": "share", "risk_tolerance": "risk",
               "taxable": "account", "retirement": "account"}[row["outcome"]]
        assert cfg[f"thesis_lambda_{key}"] == pytest.approx(row["lambda"])
