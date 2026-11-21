"""Seal on the 2022 and 2025 holdout, Python side (plan Step 0.8; Stata twin: code/lib/holdout.do).

Python never reads the raw 2022 or 2025 files. It reads
  data/derived/holdout_open.dta    whitelist only, built by code/01_build/04_holdout_waves.do
  data/sealed/holdout_sealed.dta   only through load_sealed(), which refuses while holdout_open is 0.
Asking load_holdout_open() for a column outside the whitelist and its derived controls raises SealedError
before any file is opened.
"""
from pathlib import Path

import pandas as pd

from config import load_config

ROOT = Path(__file__).resolve().parents[2]
OPEN_FILE = ROOT / "data" / "derived" / "holdout_open.dta"
SEALED_FILE = ROOT / "data" / "sealed" / "holdout_sealed.dta"
DERIVED_OPEN = ["year", "implicate", "race_white", "married_d", "kids_sq",
                "educ_hs_thesis", "educ_somecol_thesis", "educ_college_thesis",
                "educ_hs_corrected", "educ_somecol_corrected", "educ_college_corrected"]


class SealedError(RuntimeError):
    """Raised when sealed 2022/2025 data are requested while holdout_open is off."""


def is_open(cfg=None):
    cfg = load_config() if cfg is None else cfg
    return int(cfg["holdout_open"]) == 1


def holdout_waves(cfg=None):
    cfg = load_config() if cfg is None else cfg
    return [int(y) for y in str(cfg["holdout_waves"]).split()]


def allowed_columns(cfg=None):
    cfg = load_config() if cfg is None else cfg
    return set(str(cfg["holdout_whitelist"]).split()) | set(DERIVED_OPEN)


def load_holdout_open(columns, cfg=None, path=OPEN_FILE):
    """Whitelisted columns of the 2022/2025 open file."""
    cfg = load_config() if cfg is None else cfg
    bad = sorted(set(columns) - allowed_columns(cfg))
    if bad and not is_open(cfg):
        raise SealedError(f"not on the 2022/2025 whitelist while holdout_open is off: {bad}")
    return pd.read_stata(path, columns=list(columns), convert_categoricals=False)


def load_sealed(cfg=None, path=SEALED_FILE):
    """The sealed 2022/2025 variables. Refuses while holdout_open is off."""
    cfg = load_config() if cfg is None else cfg
    if not is_open(cfg):
        raise SealedError("data/sealed/ cannot be loaded while holdout_open is off (config/config.do)")
    return pd.read_stata(path, convert_categoricals=False)
