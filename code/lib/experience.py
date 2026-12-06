"""Experienced returns A(lambda) (plan Section 1.3, Section 10.4 `build_experience`).

    A_it(lambda) = sum_{k=1}^{age-1} w(k) R[t - k + shift],   w(k) = (age-k)^lambda / sum_j (age-j)^lambda

R[y] is the row labelled y in data/derived/returns_annual.dta: the real total return of calendar year y
(January of y to January of y+1). shift = 0 is calendar timing, the formula of the paper: the most recent
return in a wave-t history is that of year t-1. shift = -1 is the thesis timing, kept for Gate 0 and the
bridge: the most recent year is t-2. This is the same formula as code/01_build/03_experience.do;
tests/test_experience.py checks the two agree.
"""
import numpy as np
import pandas as pd

SHIFT = {"thesis": -1, "calendar": 0}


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


def history_returns(returns, age, wave, shift):
    """The age-1 returns of a history, most recent first (k = 1, ..., age-1)."""
    k = np.arange(1, age)
    r = returns.reindex(wave - k + shift).to_numpy(dtype=float)
    if np.isnan(r).any():
        raise ValueError(f"return series does not cover the history of age {age} in {wave}")
    return r


def segment_sizes(n, segments):
    """Lengths of `segments` consecutive pieces of a history of n years, earliest piece first.
    Every piece has floor(n/segments) years; the years left over go one each to the most recent pieces."""
    base, extra = divmod(n, segments)
    return [base + (1 if s >= segments - extra else 0) for s in range(segments)]


def segment_means(returns, age, wave, segments, shift):
    """Plain average return in each of `segments` equal pieces of a history, earliest piece first
    (thesis Table 9; Malmendier and Nagel 2011, Online Appendix E)."""
    r = history_returns(returns, age, wave, shift)[::-1]          # chronological order
    edges = np.cumsum([0] + segment_sizes(len(r), segments))
    return [float(r[a:b].mean()) for a, b in zip(edges[:-1], edges[1:])]


def form_weights(age, form, param):
    """Weights on the returns k = 1, ..., age-1 years back under one of three one-parameter forms:
    power (age-k)^param, exponential exp(-param k), hyperbolic 1/(1 + param k). They sum to one."""
    k = np.arange(1, age).astype(float)
    if form == "power":
        w = (age - k) ** param
    elif form == "exp":
        w = np.exp(-param * k)
    elif form == "hyp":
        w = 1.0 / (1.0 + param * k)
    else:
        raise ValueError(f"unknown weighting form {form}")
    return w / w.sum()


def forms_table(returns, waves, ages, segment_specs, form_grids, shift):
    """Year x age table with the segment means seg<S>_<s> (s = 1 earliest) and the experienced return
    under each alternative form, <form>_<j> with parameter form_grids[form][j]. Python twin of the
    second half of code/01_build/03_experience.do (experience_forms.dta)."""
    rows = []
    for t in waves:
        for a in ages:
            r = history_returns(returns, a, t, shift)
            row = {"year": t, "age": a}
            for S in segment_specs:
                for s, v in enumerate(segment_means(returns, a, t, S, shift), start=1):
                    row[f"seg{S}_{s}"] = v
            for form, grid in form_grids.items():
                for j, p in enumerate(grid):
                    row[f"{form}_{j}"] = float(form_weights(a, form, p) @ r)
            rows.append(row)
    return pd.DataFrame(rows)


def form_grid(cfg, form):
    """Parameter grid of a weighting form: the lambda grid for the power form, <form>_min, _step, _n otherwise."""
    if form == "power":
        return lambda_grid(cfg)
    return cfg[f"{form}_min"] + cfg[f"{form}_step"] * np.arange(cfg[f"{form}_n"])
