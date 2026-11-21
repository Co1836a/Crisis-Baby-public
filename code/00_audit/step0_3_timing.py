"""
Step 0.3: time the probit and fill in the computing budget.

Measures, on the rebuilt analysis file (thesis settings, pooled sample unless stated):
  1. a cold-start fit (implicate 1, lambda 1.0), against Stata SE's 1.4 s;
  2. warm starts along the lambda grid: Newton steps and seconds per fit, full and half samples;
  3. one bootstrap draw (households resampled within wave, weights times counts, five implicates,
     whole grid), pooled, pre-2008 and post-2008, with two ways of warm-starting a draw;
  4. throughput of two worker processes against one.
Every timing is single-threaded (BLAS limited to one thread), so seconds per fit are core-seconds.
Then the plan's job list (Step 0.3 table) is costed with these numbers.

Out: output/logs/step0_3_timing.log (printed), output/tables/computing_budget.csv
Run from the project root:   python code/00_audit/step0_3_timing.py
"""
import os

for _v in ("OPENBLAS_NUM_THREADS", "OMP_NUM_THREADS", "MKL_NUM_THREADS"):
    os.environ[_v] = "1"

import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "code" / "lib"))

import numpy as np                                                    # noqa: E402
import pandas as pd                                                   # noqa: E402

from analysis_data import load_analysis, normalise_weights, thesis_design   # noqa: E402
from bootstrap import Households, household_counts, row_counts, run_draws   # noqa: E402
from config import load_profile                                      # noqa: E402
from experience import lambda_index                                  # noqa: E402
from lambda_grid import profile_lambda                               # noqa: E402
from probit import fit_probit                                        # noqa: E402

CFG = load_profile("thesis")              # timings are for the thesis specification
L = CFG["lambda_n"]
A_COLS = [f"A_{j}" for j in range(L)]
DATA = {}


def sample(df, mask):
    """Per implicate: y, regressors other than A, weights (normalised on the pooled sample), A, households."""
    out = []
    for m in range(1, 6):
        d = df[(df.implicate == m) & mask]
        Xb, _, _ = thesis_design(d)
        out.append(dict(y=d.stock_participation.to_numpy(float), Xb=Xb, w=d.w_norm.to_numpy(float),
                        A=d[A_COLS].to_numpy(float), year=d.year.to_numpy(np.int64), yy1=d.yy1.to_numpy(np.int64)))
    keys = np.concatenate([p["year"] * 10_000_000 + p["yy1"] for p in out])
    hh = Households(keys // 10_000_000, keys % 10_000_000)
    start = 0
    for p in out:                                   # household index of every row, per implicate
        p["hh"] = hh.row_index[start:start + len(p["y"])]
        start += len(p["y"])
    return out, hh


def full_profiles(parts):
    return [profile_lambda(p["y"], p["Xb"], p["A"], p["w"]) for p in parts]


def one_draw(draw, name="pooled", per_point_start=False):
    """Bootstrap draw `draw`: profile log-likelihood summed over implicates. Returns (lambda index, beta, fits, its)."""
    parts, hh, starts = DATA[name]
    counts = household_counts(hh, draw, CFG["base_seed"])
    total = np.zeros(L)
    betas = np.zeros((5, L))
    its = 0
    for m, p in enumerate(parts):
        c = counts[p["hh"]]
        keep = c > 0
        start = starts[m] if per_point_start else starts[m][0]
        prof = profile_lambda(p["y"][keep], p["Xb"][keep], p["A"][keep], (p["w"] * c)[keep], start=start)
        total += prof.loglik
        betas[m] = prof.beta
        its += prof.iterations.sum()
    j = int(np.argmax(total))
    return j, float(betas[:, j].mean()), 5 * L, int(its)


def timed(f, *a, **k):
    t0 = time.perf_counter()
    r = f(*a, **k)
    return r, time.perf_counter() - t0


if __name__ == "__main__":
    print(f"Step 0.3 timing, {time.strftime('%d %b %Y %H:%M')}. Settings: vintage={CFG['extract_vintage']} "
          f"educ={CFG['educ_coding']} deflation={CFG['deflation']} timing={CFG['return_timing']}")
    print(f"Machine: {os.cpu_count()} cores visible; numpy {np.__version__}; all timings single-threaded.")
    df, t = timed(load_analysis, A_COLS, CFG["educ_coding"], CFG["derived"] / "scf_analysis.dta")
    w1 = df.implicate == 1
    df["w_norm"] = df.wgt * w1.sum() / df.wgt[w1].sum()       # mean one on the pooled sample, implicate 1
    print(f"Loaded {len(df):,} rows in {t:.1f} s")

    # 1. cold start, implicate 1, lambda 1.0
    d = df[w1]
    Xb, names, _ = thesis_design(d)
    X = np.column_stack([d[A_COLS[lambda_index(1.0, CFG)]].to_numpy(float), Xb])
    y, w = d.stock_participation.to_numpy(float), d.w_norm.to_numpy(float)
    fit_probit(y, X, w)                                         # warm-up
    reps = [timed(fit_probit, y, X, w) for _ in range(5)]
    cold = np.mean([r[1] for r in reps])
    print(f"\n1. Cold-start fit, pooled, implicate 1: N={len(y):,}, k={X.shape[1]}, {reps[0][0].iterations} Newton steps, "
          f"{cold:.3f} s per fit (Stata SE: 1.4 s)")
    _, t_rob = timed(fit_probit, y, X, w, robust=True)
    print(f"   with the robust covariance: {t_rob:.3f} s")

    # 2. warm starts along the grid
    print("\n2. Warm starts along the grid (51 points, implicate 1)")
    sizes, per_fit = {}, {}
    waves = CFG["waves"]
    samples = (("pooled", df.year > 0), ("pre2008", df.year <= 2007), ("post2008", df.year >= 2010),
               ("block4", df.year.isin(waves[:4])), ("window3", df.year.isin(waves[-3:])))
    for name, mask in samples:
        parts, hh = sample(df, mask)
        p = parts[0]
        prof, t = timed(profile_lambda, p["y"], p["Xb"], p["A"], p["w"])
        sizes[name] = len(p["y"])
        per_fit[("grid", name)] = t / L
        print(f"   {name:9s} N={len(p['y']):6,d}  steps: first {prof.iterations[0]}, rest mean "
              f"{prof.iterations[1:].mean():.2f}   {t / L:.4f} s per fit   {t:.1f} s per grid")
        if name == "pooled":                    # full profiles, for starting a draw at every lambda
            starts = [prof.coef for prof in full_profiles(parts)]
        else:                                   # only the first grid point is needed
            starts = [profile_lambda(q["y"], q["Xb"], q["A"][:, :1], q["w"]).coef for q in parts]
        DATA[name] = (parts, hh, starts)

    # cold vs warm at five lambda
    p = DATA["pooled"][0][0]
    warm_coef = DATA["pooled"][2][0]
    Xw = np.empty((len(p["y"]), p["Xb"].shape[1] + 1))
    Xw[:, 1:] = p["Xb"]
    diffs = []
    for lam in (0.0, 1.0, 1.2, 2.5, 5.0):
        j = lambda_index(lam, CFG)
        Xw[:, 0] = p["A"][:, j]
        c = fit_probit(p["y"], Xw, p["w"])
        w_fit = fit_probit(p["y"], Xw, p["w"], start=warm_coef[j - 1] if j > 0 else None)
        diffs.append(abs(c.loglik - w_fit.loglik))
    print(f"   cold vs warm log-likelihood at lambda 0, 1, 1.2, 2.5, 5 (weights mean one): "
          f"largest difference {max(diffs):.1e}")

    # 3. bootstrap draws
    print("\n3. One bootstrap draw: 5 implicates x 51 lambdas, households resampled within wave")
    for name in ("pooled", "pre2008", "post2008", "block4", "window3"):
        for per_point in ((False, True) if name == "pooled" else (False,)):
            (j, b, fits, its), t = timed(one_draw, 1, name, per_point)
            label = "start at full-sample fit, each lambda" if per_point else "warm along the grid"
            print(f"   {name:9s} {label:38s} {t:6.1f} s, {t / fits:.4f} s per fit, {its / fits:.2f} steps per fit"
                  f"   (draw 1: lambda {CFG['lambda_min'] + j * CFG['lambda_step']:.1f}, beta {b:.2f})")
            per_fit[("boot", name, per_point)] = t / fits

    # 4. parallel throughput
    n_jobs = min(2, os.cpu_count())
    print(f"\n4. Throughput, 2 pooled draws: 1 process against {n_jobs}")
    r1, t1 = timed(run_draws, one_draw, range(2, 4), 1)
    r2, t2 = timed(run_draws, one_draw, range(2, 4), n_jobs)
    assert r1 == r2, "parallel draws differ from serial draws"
    eff = t1 / t2 / n_jobs
    print(f"   1 process {t1:.1f} s, {n_jobs} processes {t2:.1f} s: speed-up {t1 / t2:.2f}, efficiency {eff:.0%}")

    # 5. budget
    best = "per_point" if per_fit[("boot", "pooled", True)] < per_fit[("boot", "pooled", False)] else "grid"
    pp = best == "per_point"
    adj = per_fit[("boot", "pooled", True)] / per_fit[("boot", "pooled", False)] if pp else 1.0
    boot = {k: per_fit[("boot", k, False)] * adj for k in ("pooled", "pre2008", "post2008", "block4", "window3")}
    half_boot = (boot["pre2008"] + boot["post2008"]) / 2
    half_grid = (per_fit[("grid", "pre2008")] + per_fit[("grid", "post2008")]) / 2
    share = {k: sizes[k] / sizes["pooled"] for k in sizes}
    jobs = [  # job, step, fits, share of the pooled sample, seconds per fit, note
        ("Bootstrap with lambda search, pooled", "1.4", 1000 * 61 * 5, 1.0, boot["pooled"], "bootstrap draw, pooled"),
        ("Same draws, before and after 2008", "1.4", 2 * 1000 * 61 * 5, (share["pre2008"] + share["post2008"]) / 2,
         half_boot, "bootstrap draws, pre and post"),
        ("Replicate-weight SEs, per specification", "1.4", 1000, 1.0, boot["pooled"], "fixed lambda; as a bootstrap fit"),
        ("Power simulation", "1.9", 4 * 500 * 4, 1.0, per_fit[("grid", "pooled")], "fixed lambda; 13-wave designs ~1.2x"),
        ("Shape test against noise", "2.3", 500 * 61 * 2, (share["pre2008"] + share["post2008"]) / 2, half_grid,
         "implicate 1, warm along grid"),
        ("Same-length blocks", "2.4", 4 * 500 * 61 * 5, share["block4"], boot["block4"], "bootstrap draw, 1989-1998"),
        ("Cuts everywhere", "2.5", 6 * 200 * 61 * 2, (share["pre2008"] + share["post2008"]) / 2, half_grid,
         "implicate 1, warm along grid"),
        ("Rolling windows with bands", "3.4", 9 * 500 * 61 * 5, share["window3"], boot["window3"],
         "bootstrap draw, 2013-2019"),
    ]
    rows = []
    for job, step, fits, share, s, note in jobs:
        core_h = fits * s / 3600
        rows.append(dict(job=job, step=step, fits=fits, sample_share=round(share, 2), seconds_per_fit=round(s, 4),
                         core_hours=round(core_h, 2), hours_2_cores=round(core_h / (n_jobs * eff), 2), note=note))
    phase4 = sum(r["core_hours"] for r in rows if r["step"] in ("2.3", "2.4", "2.5", "3.4")) * 13 / 11
    total = sum(r["core_hours"] for r in rows) + phase4
    rows.append(dict(job="Phase 4 rerun of Steps 2.3-3.4 with 13 waves", step="4", fits=None, sample_share=None,
                     seconds_per_fit=None, core_hours=round(phase4, 2), hours_2_cores=round(phase4 / (n_jobs * eff), 2),
                     note="the four jobs above, scaled by 13/11"))
    rows.append(dict(job="Total", step="", fits=sum(r["fits"] or 0 for r in rows), sample_share=None, seconds_per_fit=None,
                     core_hours=round(total, 2), hours_2_cores=round(total / (n_jobs * eff), 2), note=""))
    tab = pd.DataFrame(rows)
    print(f"\n5. Budget (bootstrap draws warm-started: {'at the full-sample fit for each lambda' if pp else 'along the grid'};"
          f" {n_jobs}-core hours at the measured {eff:.0%} efficiency)")
    print(tab.to_string(index=False))
    tab.to_csv(ROOT / "output" / "tables" / "computing_budget.csv", index=False)
    print("\nWritten: output/tables/computing_budget.csv")
