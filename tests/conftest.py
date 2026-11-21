"""Shared fixtures. Run from the project root:  python -m pytest tests
Tests that need Stata-built files in data/derived/ are skipped if those files are missing."""
import sys
from pathlib import Path

import numpy as np
import pytest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "code" / "lib"))

from config import load_config  # noqa: E402

DERIVED = ROOT / "data" / "derived"


@pytest.fixture(scope="session")
def cfg():
    return load_config()


@pytest.fixture(scope="session")
def analysis(cfg):
    path = DERIVED / "scf_analysis.dta"
    if not path.exists():
        pytest.skip("data/derived/scf_analysis.dta not built; run run_all.do")
    from analysis_data import load_analysis
    return load_analysis([f"A_{j}" for j in range(cfg["lambda_n"])], cfg["educ_coding"])


@pytest.fixture(scope="session")
def pooled_imp1(analysis):
    """Pooled sample, implicate 1: y, regressors other than A, raw weights, A matrix."""
    from analysis_data import thesis_design
    d = analysis[analysis.implicate == 1]
    Xb, _, rows = thesis_design(d)
    assert rows.all()
    A = d[[c for c in d.columns if c.startswith("A_")]].to_numpy(float)
    return d.stock_participation.to_numpy(float), Xb, d.wgt.to_numpy(float), A
