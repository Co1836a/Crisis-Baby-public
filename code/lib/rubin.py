"""Rubin's (1987) rules for one coefficient (Python twin of code/lib/rubin.do).

Total variance T = mean within-implicate variance + (1 + 1/M) * between-implicate variance.
Degrees of freedom: (M-1) * (1 + 1/r)^2 with r = (1 + 1/M) B / W.
"""
from typing import NamedTuple

import numpy as np


class Combined(NamedTuple):
    b: float
    se: float
    within: float
    between: float
    df: float


def rubin_scalar(estimates, variances):
    b, v = np.asarray(estimates, dtype=float), np.asarray(variances, dtype=float)
    m = len(b)
    within, between = v.mean(), b.var(ddof=1)
    total = within + (1 + 1 / m) * between
    r = (1 + 1 / m) * between / within
    df = np.inf if r == 0 else (m - 1) * (1 + 1 / r) ** 2
    return Combined(float(b.mean()), float(np.sqrt(total)), float(within), float(between), float(df))
