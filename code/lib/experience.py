"""Experienced returns A(lambda) (plan Section 1.3, Section 10.4 `build_experience`).

    A_it(lambda) = sum_{k=1}^{age-1} w(k) R[t - k + shift],   w(k) = (age-k)^lambda / sum_j (age-j)^lambda

R[y] is the row labelled y in data/derived/returns_annual.dta: the real total return from January
y-1 to January y. shift = 0 is the thesis timing (the most recent return in a wave-t history is the
row t-1, i.e. calendar year t-2); shift = 1 is calendar timing (calendar year t-1). This is the same
formula as code/01_build/03_experience.do; tests/test_experience.py checks the two agree.
"""
import numpy as np
import pandas as pd

SHIFT = {"thesis": 0, "calendar": 1}


def history_weights(age, lam):
    """Weights on the returns k = 1, ..., age-1 years before the survey; they sum to one."""
    k = np.arange(1, age)
    w = (age - k).astype(float) ** lam
    return w / w.sum()


def experience(returns, age, wave, lam, shift):
    """A for one age and wave. `returns` is a Series indexed by year label."""
    k = np.arange(1, age)
    r = returns.reindex(wave - k + shift).to_numpy(dtype=float)
    if np.isnan(r).any():
        raise ValueError(f"return series does not cover the history of age {age} in {wave}")
    return float(history_weights(age, lam) @ r)


def experience_table(returns, waves, ages, lambdas, shift):
    """DataFrame with year, age and one column A_j per lambda_j (j = 0, 1, ...)."""
    rows = []
    for t in waves:
        for a in ages:
            rows.append([t, a] + [experience(returns, a, t, lam, shift) for lam in lambdas])
    return pd.DataFrame(rows, columns=["year", "age"] + [f"A_{j}" for j in range(len(lambdas))])


def lambda_grid(cfg):
    """The lambda grid of config/config.do: lambda_min + j*lambda_step, j = 0, ..., lambda_n-1."""
    return cfg["lambda_min"] + cfg["lambda_step"] * np.arange(cfg["lambda_n"])


def lambda_index(lam, cfg):
    """Column index j of A_j for a given lambda on the configured grid."""
    j = int(round((lam - cfg["lambda_min"]) / cfg["lambda_step"]))
    if not 0 <= j < cfg["lambda_n"] or abs(lambda_grid(cfg)[j] - lam) > 1e-9:
        raise ValueError(f"lambda {lam} is not on the configured grid")
    return j
