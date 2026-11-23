"""The two-period participation model of plan Step 2.1 (Stata twin: twoperiod_terms in code/lib/estimate.do).

    z = b_pre A(lambda_pre) Pre + b_post A(lambda_post) Post + g'x + f_p(age) + year effects

fitted on the pooled sample, with one set of control coefficients g and an age profile f_p that is
    common   one set of age dummies for both periods (the pooled model of Phase 1 with two slopes)
    tilt     the common dummies plus phi x (age - centre)/10 after 2008: a linear tilt of the profile
             (centre: the middle of the age range; with year effects in the model it only shifts them)
    period   a second set of age dummies after 2008: period-specific profiles
Pre and Post are the waves before and from post_start (config/config.do). With a common profile the slopes
are identified from all the variation of A within age and within wave, including the part that is "how much
did this age's experienced return change between the two periods"; a one-off shift in which ages hold stocks
has exactly that form and biases them. Period-specific profiles absorb any such shift: the slopes then rest
on the wave-to-wave changes within each period only. Splitting the sample in two (the pre- and post-2008
rows of Phase 1) is the further step in which every control coefficient differs by period as well.

design()               the regressors, in the order: A x Pre, A x Post, the profile terms, then thesis_design
fit_two()              the probit on each implicate
profile_coordinate()   the log-likelihood over the grid of one period's lambda, the other's held fixed
search_two()           the pair (lambda_pre, lambda_post) by alternating the two searches until neither moves
"""
from typing import NamedTuple

import numpy as np

from analysis_data import thesis_design
from experience import lambda_grid, lambda_index
from probit import fit_probit

PROFILES = ("common", "tilt", "period")
IMPLICATES = [1, 2, 3, 4, 5]


def post_indicator(d, cfg):
    return (d.year >= cfg["post_start"]).to_numpy(float)


def profile_terms(d, cfg, profile):
    """Columns that let the age profile differ after 2008, and their names."""
    post = post_indicator(d, cfg)
    if profile == "common":
        return np.empty((len(d), 0)), []
    if profile == "tilt":
        centre = (cfg["age_min"] + cfg["age_max"]) / 2
        return (post * (d.age.to_numpy(float) - centre) / 10)[:, None], ["age_tilt_post"]
    if profile == "period":
        ages = sorted(d.age.unique())[1:]                      # lowest age: absorbed by the year effects
        return np.column_stack([post * (d.age == a).to_numpy(float) for a in ages]), [f"agepost_{a}" for a in ages]
    raise ValueError(f"profile must be one of {PROFILES}, got {profile!r}")


def controls(d, cfg, profile, pension):
    """Everything but the two experience columns: the profile terms, then the controls of thesis_design."""
    Xb, names, rows = thesis_design(d, pension)
    assert rows.all()
    T, tnames = profile_terms(d, cfg, profile)
    return np.column_stack([T, Xb]), tnames + names


def experience_columns(d, cfg, a_cols, lam_pre, lam_post):
    """A(lambda_pre) on the pre-2008 rows and A(lambda_post) on the post-2008 rows, zero elsewhere (n, 2)."""
    post = post_indicator(d, cfg)
    return np.column_stack([d[a_cols[lambda_index(lam_pre, cfg)]].to_numpy(float) * (1 - post),
                            d[a_cols[lambda_index(lam_post, cfg)]].to_numpy(float) * post])


def design(d, cfg, a_cols, lam_pre, lam_post, profile, pension):
    C, names = controls(d, cfg, profile, pension)
    return np.column_stack([experience_columns(d, cfg, a_cols, lam_pre, lam_post), C]), ["A_pre", "A_post"] + names


class TwoFit(NamedTuple):
    coef: np.ndarray       # all coefficients: b_pre, b_post, profile terms, controls
    cov: np.ndarray        # robust covariance (None if robust=False)
    loglik: float
    n: int
    names: list


def fit_two(df, cfg, a_cols, lam_pre, lam_post, profile, pension, robust=True, outcome="stock_participation"):
    """One TwoFit per implicate; weights are the column w (mean one on the pooled sample of implicate 1)."""
    fits = []
    for m in IMPLICATES:
        d = df[df.implicate == m]
        X, names = design(d, cfg, a_cols, lam_pre, lam_post, profile, pension)
        res = fit_probit(d[outcome].to_numpy(float), X, d.w.to_numpy(float), robust=robust)
        if not res.converged:
            raise RuntimeError(f"two-period probit did not converge (implicate {m})")
        fits.append(TwoFit(res.coef, res.cov, res.loglik, len(d), names))
    return fits


def profile_coordinate(df, cfg, a_cols, coordinate, other, profile, pension, outcome="stock_participation"):
    """Log-likelihood of each implicate at every grid value of one period's lambda (`coordinate`: "pre" or
    "post"), the other period's lambda held at `other`; everything else re-estimated, warm starts along the
    grid. Returns (loglik (5, L), b_pre (5, L), b_post (5, L))."""
    if coordinate not in ("pre", "post"):
        raise ValueError("coordinate must be pre or post")
    L = len(a_cols)
    ll, b0, b1 = (np.empty((len(IMPLICATES), L)) for _ in range(3))
    for i, m in enumerate(IMPLICATES):
        d = df[df.implicate == m]
        C, _ = controls(d, cfg, profile, pension)
        post = post_indicator(d, cfg)
        A = d[a_cols].to_numpy(float)
        X = np.empty((len(d), 2 + C.shape[1]))
        X[:, 2:] = C
        fixed = A[:, lambda_index(other, cfg)]
        if coordinate == "pre":
            X[:, 1] = fixed * post
        else:
            X[:, 0] = fixed * (1 - post)
        y, w = d[outcome].to_numpy(float), d.w.to_numpy(float)
        start = None
        for j in range(L):
            if coordinate == "pre":
                X[:, 0] = A[:, j] * (1 - post)
            else:
                X[:, 1] = A[:, j] * post
            res = fit_probit(y, X, w, start=start)
            if not res.converged:
                raise RuntimeError(f"two-period probit did not converge (implicate {m}, grid point {j})")
            ll[i, j], b0[i, j], b1[i, j], start = res.loglik, res.coef[0], res.coef[1], res.coef
    return ll, b0, b1


def search_two(df, cfg, a_cols, profile, pension, start, max_sweeps=6, cache=None, log=print):
    """The pair (lambda_pre, lambda_post) with the highest log-likelihood summed over the five implicates,
    found by alternating the two one-dimensional grid searches from `start` = (lambda_pre, lambda_post) until
    neither moves. Each search covers the whole grid, so the result is the best value along both grid lines
    through it; it is the best pair on the whole grid unless the surface has a ridge that runs diagonally,
    which the weak link between the two periods (they share only the control coefficients) makes unlikely.
    `cache` (a dict) keeps finished searches by (coordinate, other lambda), so an interrupted run can go on.
    Returns (lambda_pre, lambda_post, searches): searches[("post", lambda_pre)] = (loglik, b_pre, b_post)."""
    grid = lambda_grid(cfg)
    cache = {} if cache is None else cache
    lam = {"pre": float(start[0]), "post": float(start[1])}

    def best(coordinate):
        other = lam["post" if coordinate == "pre" else "pre"]
        key = (coordinate, round(other, 6))
        if key not in cache:
            cache[key] = profile_coordinate(df, cfg, a_cols, coordinate, other, profile, pension)
            log(f"{profile}: searched lambda_{coordinate} with the other at {other:.1f}")
        return round(float(grid[int(np.argmax(cache[key][0].sum(axis=0)))]), 6)

    for _ in range(max_sweeps):
        new_post = best("post")
        moved = new_post != lam["post"]
        lam["post"] = new_post
        new_pre = best("pre")
        moved = moved or new_pre != lam["pre"]
        lam["pre"] = new_pre
        if not moved:
            return lam["pre"], lam["post"], cache
    raise RuntimeError(f"{profile}: the alternating search did not settle in {max_sweeps} sweeps")


# --- replicate-weight estimates of the two slopes (plan Step 1.4 recipe, code/lib/replicate.py) ---------------
def spec_name(profile, lam_pre, lam_post):
    return f"two_{profile}_{lam_pre:g}_{lam_post:g}"


def replicate_two(df, cfg, a_cols, W_imp1, profile, lam_pre, lam_post, pension, folder, jobs=1, part=250,
                  budget=None, clock=None, log=print):
    """(b_pre, b_post) on implicate 1 with each replicate weight (the columns of W_imp1, rows as the
    implicate-1 rows of df) -> <folder>/<spec>.csv (profile, lambda_pre, lambda_post, r, b_pre, b_post).
    The replicates are done in parts of `part`, each saved as <spec>_r<A>-<B>.csv, so that a run cut short
    goes on where it stopped; with `budget` (seconds) and `clock` (a function returning the seconds used so
    far) no new part is started once the budget is spent. Returns True when the spec is complete."""
    import pandas as pd
    from replicate import fit_replicates
    name = spec_name(profile, lam_pre, lam_post)
    final = folder / f"{name}.csv"
    if final.exists():
        return True
    d = df[df.implicate == 1]
    X, _ = design(d, cfg, a_cols, lam_pre, lam_post, profile, pension)
    y, w = d.stock_participation.to_numpy(float), d.w.to_numpy(float)
    start = None
    R = W_imp1.shape[1]
    parts = [(a, min(a + part - 1, R)) for a in range(1, R + 1, part)]
    for a, b in parts:
        path = folder / f"{name}_r{a}-{b}.csv"
        if path.exists():
            continue
        if budget is not None and clock() > budget:
            return False
        if start is None:
            start = fit_probit(y, X, w).coef
        est = fit_replicates(y, X, W_imp1[:, a - 1:b], start, column=[0, 1], jobs=jobs)
        pd.DataFrame({"profile": profile, "lambda_pre": lam_pre, "lambda_post": lam_post, "r": np.arange(a, b + 1),
                      "b_pre": est[:, 0], "b_post": est[:, 1]}).to_csv(path, index=False, float_format="%.12g")
        log(f"{name}: replicates {a}-{b} done")
    joined = pd.concat([pd.read_csv(folder / f"{name}_r{a}-{b}.csv") for a, b in parts]).sort_values("r")
    assert joined.r.tolist() == list(range(1, R + 1))
    joined.to_csv(final, index=False, float_format="%.12g")
    return True


def write_draws_two(folder, tag, path):
    """Every complete two-period spec of this specification, in one file for Stata: profile, lambda_pre,
    lambda_post, r, b_pre, b_post, tag."""
    import re
    import pandas as pd
    files = sorted(f for f in folder.glob("two_*.csv") if not re.search(r"_r\d+-\d+\.csv$", f.name))
    if files:
        pd.concat([pd.read_csv(f) for f in files]).assign(tag=tag).to_csv(path, index=False, float_format="%.12g")


def read_draws_two(folder, profile, lam_pre, lam_post):
    """The replicate estimates of one spec, in the order r = 1, ..., R: (R, 2) array (b_pre, b_post)."""
    import pandas as pd
    path = folder / f"{spec_name(profile, lam_pre, lam_post)}.csv"
    if not path.exists():
        raise FileNotFoundError(f"{path.name}: run the replicates mode first")
    return pd.read_csv(path).sort_values("r")[["b_pre", "b_post"]].to_numpy(float)
