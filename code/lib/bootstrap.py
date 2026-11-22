"""Household bootstrap by weights (plan Steps 0.3 and 1.4, Section 10.4 `bootstrap_procedure`).

A draw picks households with replacement, separately within each stratum (default: survey wave, so
every wave keeps its sample size, as in the SCF's independent cross-sections). Instead of copying
rows, each household's weight is multiplied by the number of times it is picked; all five implicates
of a household get the same count. The log-likelihood, and so every estimate, is then identical to
the copied-rows version (tests/test_bootstrap.py). Households picked zero times are dropped from the
fit, which saves about a third of the work.

Seeds: draw d uses numpy's default generator seeded with base_seed + d, so the draws do not depend
on how many processes run them or in what order.
"""
import multiprocessing
import os
from concurrent.futures import ProcessPoolExecutor

import numpy as np


class Households:
    """Maps rows (household x implicate) to unique households, in a fixed sorted order."""

    def __init__(self, year, yy1):
        keys = np.asarray(year, dtype=np.int64) * 10_000_000 + np.asarray(yy1, dtype=np.int64)
        self.keys, self.row_index = np.unique(keys, return_inverse=True)
        self.stratum = self.keys // 10_000_000          # survey wave of each household
        self.n = len(self.keys)


def household_counts(households, draw, base_seed, stratified=True):
    """Times each household is picked in bootstrap draw `draw` (an integer, 1, 2, ...)."""
    rng = np.random.default_rng(base_seed + draw)
    counts = np.zeros(households.n, dtype=np.int64)
    groups = np.unique(households.stratum) if stratified else [None]
    for s in groups:
        idx = np.arange(households.n) if s is None else np.flatnonzero(households.stratum == s)
        counts[idx] = rng.multinomial(len(idx), np.full(len(idx), 1.0 / len(idx)))
    return counts


def row_counts(households, counts):
    """Count for every row (household x implicate)."""
    return counts[households.row_index]


def copied_rows(households, counts):
    """Row indices of the equivalent copied-rows sample (used only to test the weight version)."""
    rc = row_counts(households, counts)
    return np.repeat(np.arange(len(rc)), rc)


def worker_pool(jobs, initializer=None, initargs=()):
    """jobs worker processes, each started fresh ("spawn", as Windows always does) and using one BLAS thread.
    Forking a process whose BLAS threads have run can leave the children hanging; one thread per worker keeps
    jobs processes on jobs cores."""
    for var in ("OPENBLAS_NUM_THREADS", "MKL_NUM_THREADS", "OMP_NUM_THREADS"):
        os.environ[var] = "1"
    return ProcessPoolExecutor(max_workers=jobs, mp_context=multiprocessing.get_context("spawn"),
                               initializer=initializer, initargs=initargs)


def run_draws(procedure, draws, n_jobs=1):
    """Apply procedure(draw) to each draw number; in parallel if n_jobs > 1. Results in draw order."""
    draws = list(draws)
    if n_jobs <= 1:
        return [procedure(d) for d in draws]
    with ProcessPoolExecutor(max_workers=n_jobs) as pool:
        return list(pool.map(procedure, draws))
