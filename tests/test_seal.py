"""Holdout seal (plan Step 0.8, Section 10.5): sealed 2022/2025 data cannot be loaded while holdout_open is off."""
import re
from pathlib import Path

import pandas as pd
import pytest

import holdout
from conftest import ROOT


def test_config_keeps_the_seal_closed(cfg):
    assert int(cfg["holdout_open"]) == 0, "holdout_open must stay 0 until Phase 4"
    assert holdout.holdout_waves(cfg) == [2022, 2025]


def test_load_sealed_refuses(cfg):
    with pytest.raises(holdout.SealedError):
        holdout.load_sealed(cfg)


@pytest.mark.parametrize("column", ["equity", "liq", "fin", "income", "thrift", "stocks", "reteq", "lf", "x3014"])
def test_open_file_refuses_sealed_columns_before_reading(cfg, column, tmp_path):
    never = tmp_path / "does_not_exist.dta"          # the error must come before any file is opened
    with pytest.raises(holdout.SealedError):
        holdout.load_holdout_open(["y1", column], cfg, path=never)


def test_open_file_holds_only_the_whitelist(cfg):
    if not holdout.OPEN_FILE.exists():
        pytest.skip("holdout_open.dta not built; run run_all.do")
    with pd.read_stata(holdout.OPEN_FILE, iterator=True) as r:
        names = set(r.variable_labels())
    assert names <= holdout.allowed_columns(cfg)
    d = holdout.load_holdout_open(["year", "age", "implicate"], cfg)
    assert sorted(d.year.unique()) == holdout.holdout_waves(cfg)
    assert d.age.between(cfg["age_min"], cfg["age_max"]).all()


def test_no_code_reads_holdout_files_directly():
    """Only the build step and the seal itself may name the raw 2022/2025 files or data/sealed/."""
    allowed = {ROOT / "code" / "01_build" / "04_holdout_waves.do", ROOT / "code" / "lib" / "holdout.do",
               ROOT / "code" / "lib" / "holdout.py", ROOT / "tests" / "stata" / "test_seal.do",
               ROOT / "tests" / "test_seal.py"}
    pattern = re.compile(r"data/sealed|rscfp20(22|25)|p(22|25)i6")
    offenders = []
    for path in list((ROOT / "code").rglob("*")) + list((ROOT / "tests").rglob("*")):
        if path.suffix in {".py", ".do"} and path not in allowed and pattern.search(path.read_text()):
            offenders.append(str(path.relative_to(ROOT)))
    assert offenders == []
