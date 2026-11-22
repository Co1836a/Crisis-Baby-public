"""Pension controls (plan Step 1.5): the switch, the design matrix and the eligibility variables."""
import numpy as np
import pandas as pd
import pytest

from analysis_data import PENSION_COLUMNS, PENSION_CONTROLS, thesis_design


def toy(n=400, seed=0):
    rng = np.random.default_rng(seed)
    d = pd.DataFrame({"year": rng.choice([2004, 2007], n), "age": rng.choice([30, 40, 50], n),
                      "log_income": rng.normal(11, 1, n), "log_liq": rng.normal(8, 2, n)})
    for c in ["educ_hs", "educ_somecol", "educ_college", "married_d", "race_white", "retired", "self_employed",
              "has_db_pension", "has_dc_pension", "plan_eligible", "plan_offered"]:
        d[c] = rng.integers(0, 2, n)
    d["kids"] = rng.integers(0, 4, n)
    d["kids_sq"] = d.kids ** 2
    return d


def test_switch_value_is_known(cfg):
    assert cfg["pension_control"] in PENSION_CONTROLS


def test_each_value_changes_only_the_pension_columns():
    d = toy()
    names = {p: thesis_design(d, p)[1] for p in PENSION_CONTROLS}
    other = {p: [n for n in names[p] if n not in ("has_dc_pension", "plan_eligible", "plan_offered")] for p in names}
    assert all(other[p] == other["none"] for p in names)                  # same controls, same order
    assert "has_db_pension" in other["none"]                              # DB coverage in every set
    for p, added in (("thesis", "has_dc_pension"), ("eligibility", "plan_eligible"), ("offered", "plan_offered")):
        assert [n for n in names[p] if n not in other["none"]] == [added]
    assert names["none"] == other["none"]


def test_default_is_the_thesis_design():
    """Gate 0 and the bridge call thesis_design(d) and must keep the thesis controls."""
    d = toy()
    X0, names0, _ = thesis_design(d)
    X1, names1, _ = thesis_design(d, "thesis")
    assert names0 == names1 and np.array_equal(X0, X1)
    assert names0[names0.index("self_employed") + 1:names0.index("self_employed") + 3] == ["has_db_pension", "has_dc_pension"]


def test_unknown_value_is_refused():
    with pytest.raises(ValueError):
        thesis_design(toy(), "holding")


def test_eligibility_variables_in_the_build(cfg):
    path = cfg["derived"] / "scf_households.dta"
    if not path.exists():
        pytest.skip("data/derived/scf_households.dta not built; run run_all.do")
    with pd.read_stata(path, iterator=True) as reader:
        if not set(PENSION_COLUMNS) <= set(reader.variable_labels()):
            pytest.skip("scf_households.dta was built before Step 1.5; run run_all.do")
    d = pd.read_stata(path, columns=["year", "wgt", "has_dc_pension"] + PENSION_COLUMNS, convert_categoricals=False)
    assert d[PENSION_COLUMNS].isin([0, 1]).all().all()
    assert (d.plan_offered >= d.plan_eligible).all()
    # Holding an account plan (THRIFT > 0: accounts on current jobs) implies being in a plan. In 1989-2019
    # there is no exception; the test leaves room for a few in later waves.
    assert d.plan_eligible[d.has_dc_pension == 1].mean() > 0.99
    share = d.groupby("year").apply(lambda g: np.average(g.plan_eligible, weights=g.wgt), include_groups=False)
    assert share.between(0.45, 0.62).all()                              # flat across waves, unlike holding
