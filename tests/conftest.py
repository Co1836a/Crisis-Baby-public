"""Shared fixtures. Run from the project root:  python -m pytest tests
Tests that need Stata-built files in data/derived/ are skipped if those files are missing."""
import sys
from pathlib import Path

import numpy as np
import pytest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "code" / "lib"))

from config import load_profile  # noqa: E402

DERIVED = ROOT / "data" / "derived"


@pytest.fixture(scope="session")
def cfg():
    """The settings in config/config.do (the main build, data/derived/)."""
    return load_profile("main")


@pytest.fixture(scope="session")
def thesis_cfg():
    """The thesis profile (data/derived/profiles/thesis/), rebuilt by the Gate 0 test in run_all.do."""
    return load_profile("thesis")


@pytest.fixture(scope="session")
def analysis(cfg):
    path = cfg["derived"] / "scf_households.dta"
    if not path.exists():
        pytest.skip("data/derived/scf_households.dta not built; run run_all.do")
    from analysis_data import load_analysis
    return load_analysis([f"A_{j}" for j in range(cfg["lambda_n"])], cfg["educ_coding"], derived=cfg["derived"])


@pytest.fixture(scope="session")
def pooled_imp1(analysis):
    """Pooled sample, implicate 1: y, regressors other than A, raw weights, A matrix."""
    from analysis_data import thesis_design
    d = analysis[analysis.implicate == 1]
    Xb, _, rows = thesis_design(d)
    assert rows.all()
    A = d[[c for c in d.columns if c.startswith("A_")]].to_numpy(float)
    return d.stock_participation.to_numpy(float), Xb, d.wgt.to_numpy(float), A
