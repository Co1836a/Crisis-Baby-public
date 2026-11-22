"""Step 1.4, Python part: the bootstrap that redoes the lambda search in every draw (plan Step 1.4).

    python code/02_analysis/18_bootstrap.py run [--jobs J] [--draws A-B]    draws in chunks; can be stopped and
                                                                           restarted (run_bootstrap.bat)
    python code/02_analysis/18_bootstrap.py status                         chunks done and left
    python code/02_analysis/18_bootstrap.py collect                        chunks -> output/tables/bootstrap_draws.csv
    python code/02_analysis/18_bootstrap.py check                          draw 1 for Stata to check (18_bootstrap.do):
                                                                           its counts and the Python fits
    python code/02_analysis/18_bootstrap.py python | compare | table       the summary table, as the other scripts

Draw d (1 to boot_draws): households are drawn with replacement within each survey wave, so every wave keeps
its size; the five implicates of a household get the same count; weights are multiplied by the counts and
households drawn zero times are left out (code/lib/bootstrap.py; seed base_seed + d; decision 27). The same
draw serves the pooled, before-2008 and after-2008 samples, so differences between the periods get intervals.
In each draw and sample the participation probit of the main specification is refitted at every lambda of the
grid on each implicate (warm starts along the grid), and lambda is chosen by the rule of Step 1.3. Recorded:
the lambda chosen by the five-implicate sum and on implicate 1; the coefficient (mean of the five implicates)
at the chosen lambda, at the lambda the full sample chooses, and at the pooled full-sample lambda (one common
lambda for comparing the periods); and in the chunk files the whole profile (summed log-likelihood and mean
coefficient at every grid point).

Chunks of boot_chunk draws go to data/derived/bootstrap/<tag>/draws_<first>-<last>.npz (<tag>: config.spec_tag)
when they are complete, written under a temporary name and then renamed: a stopped run loses at most the
chunks in progress, and `run` skips the chunks that exist. Draws depend only on base_seed + d, so the number
of processes (boot_jobs) and the order do not change any result.
"""
import os
import sys
import time
from pathlib import Path

import numpy as np
import pandas as pd

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "code" / "lib"))
sys.path.insert(0, str(ROOT / "code" / "02_analysis"))

from analysis_data import thesis_design                         # noqa: E402
from bootstrap import Households, household_counts, worker_pool  # noqa: E402
from compare import compare_tables                              # noqa: E402
from config import load_profile, spec_tag                       # noqa: E402
from estimate import IMPLICATES, SAMPLES, sample_mask           # noqa: E402
from experience import lambda_grid, lambda_index                # noqa: E402
from lambda_grid import profile_lambda                          # noqa: E402
from lambda_rule import chosen_lambda                           # noqa: E402
from probit import fit_probit                                   # noqa: E402

TABLES = ROOT / "output" / "tables"
FIELDS = ["lam_sum5", "lam_imp1", "beta_chosen", "beta_full", "beta_common"]
KEYS = ["sample", "stat"]


def folder(cfg):
    return ROOT / "data" / "derived" / "bootstrap" / spec_tag(cfg)


# --- the data, once per process ----------------------------------------------------------------------------
_W = {}


def _init_worker():
    """Loads the data and builds the designs (each worker process does this once)."""
    search = __import__("10_lambda_search")
    cfg = load_profile("main")
    df, grids, cols = search.load_with_experience(cfg, python_experience=False, outcomes=["stock_participation"])
    grid = lambda_grid(cfg)
    hh = Households(df.year.to_numpy(), df.yy1.to_numpy())
    parts = {}
    for s in SAMPLES:
        mask = sample_mask(df, s, cfg).to_numpy()
        for m in IMPLICATES:
            rows = np.flatnonzero(mask & (df.implicate == m).to_numpy())
            d = df.iloc[rows]
            Xb, _, ok = thesis_design(d, cfg["pension_control"])
            assert ok.all()
            A = d[cols["power"]].to_numpy(float)
            y, w = d.stock_participation.to_numpy(float), d.w.to_numpy(float)
            start = fit_probit(y, np.column_stack([A[:, 0], Xb]), w).coef       # full sample, first grid point
            parts[(s, m)] = (rows, y, Xb, A, w, start)
    full = {s: lambda_index(chosen_lambda(cfg, "participation", s), cfg) for s in SAMPLES}
    _W.update(cfg=cfg, grid=grid, hh=hh, parts=parts, full=full, common=lambda_index(chosen_lambda(cfg, "participation", "pooled"), cfg))


def _draw(d):
    cfg, grid, hh, parts = _W["cfg"], _W["grid"], _W["hh"], _W["parts"]
    rc = household_counts(hh, d, int(cfg["base_seed"]))[hh.row_index]
    res = {f: np.empty(len(SAMPLES)) for f in FIELDS}
    ll_out, beta_out = np.empty((len(SAMPLES), len(grid))), np.empty((len(SAMPLES), len(grid)))
    for i, s in enumerate(SAMPLES):
        ll, beta = np.empty((len(IMPLICATES), len(grid))), np.empty((len(IMPLICATES), len(grid)))
        for k, m in enumerate(IMPLICATES):
            rows, y, Xb, A, w, start = parts[(s, m)]
            c = rc[rows]
            keep = c > 0
            prof = profile_lambda(y[keep], Xb[keep], A[keep], w[keep] * c[keep], start=start)
            ll[k], beta[k] = prof.loglik, prof.beta
        total, mean_beta = ll.sum(axis=0), beta.mean(axis=0)
        j5, j1 = int(np.argmax(total)), int(np.argmax(ll[0]))
        res["lam_sum5"][i], res["lam_imp1"][i] = grid[j5], grid[j1]
        res["beta_chosen"][i], res["beta_full"][i] = mean_beta[j5], mean_beta[_W["full"][s]]
        res["beta_common"][i] = mean_beta[_W["common"]]
        ll_out[i], beta_out[i] = total, mean_beta
    return d, res, ll_out, beta_out


# --- run, status, collect -----------------------------------------------------------------------------------
def chunk_name(a, b):
    return f"draws_{a:05d}-{b:05d}.npz"


def chunks(cfg, first=1, last=None):
    last = int(cfg["boot_draws"]) if last is None else last
    size = int(cfg["boot_chunk"])
    return [(a, min(a + size - 1, last)) for a in range(first, last + 1, size)]


def run(first, last, jobs):
    cfg = load_profile("main")
    out = folder(cfg)
    out.mkdir(parents=True, exist_ok=True)
    todo = [c for c in chunks(cfg, first, last) if not (out / chunk_name(*c)).exists()]
    print(f"Bootstrap, specification {spec_tag(cfg)}: {len(todo)} chunks of {cfg['boot_chunk']} draws to do, "
          f"{jobs} processes. Results: {out.relative_to(ROOT)}", flush=True)
    if not todo:
        return
    grid = lambda_grid(cfg)
    t_start, done = time.time(), 0
    pool = worker_pool(jobs, _init_worker) if jobs > 1 else None
    if pool is None:
        _init_worker()
    try:
        for a, b in todo:
            draws = range(a, b + 1)
            results = list(pool.map(_draw, draws)) if pool else [_draw(d) for d in draws]
            arrays = {f: np.array([r[1][f] for r in results]) for f in FIELDS}
            tmp = out / (chunk_name(a, b) + ".tmp.npz")
            np.savez(tmp, draws=np.array(list(draws)), samples=np.array(SAMPLES), grid=grid, tag=spec_tag(cfg),
                     ll_sum5=np.array([r[2] for r in results]), beta_mean5=np.array([r[3] for r in results]), **arrays)
            os.replace(tmp, out / chunk_name(a, b))
            done += 1
            per = (time.time() - t_start) / done
            print(f"{time.strftime('%H:%M')}  draws {a}-{b} done ({done} of {len(todo)} chunks); "
                  f"about {per * (len(todo) - done) / 60:.0f} minutes left", flush=True)
    finally:
        if pool:
            pool.shutdown(cancel_futures=True)


def status():
    cfg = load_profile("main")
    out = folder(cfg)
    every = chunks(cfg)
    have = [c for c in every if (out / chunk_name(*c)).exists()]
    print(f"{spec_tag(cfg)}: {len(have)} of {len(every)} chunks done ({len(have) * int(cfg['boot_chunk'])} draws at most)")


def collect():
    cfg = load_profile("main")
    out = folder(cfg)
    rows, missing = [], []
    for a, b in chunks(cfg):
        path = out / chunk_name(a, b)
        if not path.exists():
            missing.append(f"{a}-{b}")
            continue
        z = np.load(path)
        if str(z["tag"]) != spec_tag(cfg) or not np.allclose(z["grid"], lambda_grid(cfg)):
            sys.exit(f"{path.name} belongs to another specification")
        for i, d in enumerate(z["draws"]):
            for j, s in enumerate(z["samples"]):
                rows.append({"draw": int(d), "sample": str(s), **{f: float(z[f][i, j]) for f in FIELDS}})
    if missing:
        print(f"not done yet: draws {', '.join(missing)}")
    res = pd.DataFrame(rows).sort_values(["draw", "sample"], key=lambda c: c.map({s: k for k, s in enumerate(SAMPLES)}) if c.name == "sample" else c)
    grid = lambda_grid(cfg)
    res["at_edge"] = ((res.lam_sum5 - grid[0]).abs() < 1e-9) | ((res.lam_sum5 - grid[-1]).abs() < 1e-9)
    res["at_edge"] = res.at_edge.astype(int)
    res["tag"] = spec_tag(cfg)
    res.to_csv(TABLES / "bootstrap_draws.csv", index=False, float_format="%.10g")
    print(f"{res.draw.nunique()} draws written to output/tables/bootstrap_draws.csv")


# --- the check of draw 1 by Stata ---------------------------------------------------------------------------
def check():
    """Counts of draw 1 (year, yy1, count; data/derived/bootstrap/check_counts.csv) for 18_bootstrap.do, and the
    Python coefficient at the full-sample lambda of each sample on each implicate in that draw, which Stata
    re-estimates (output/tables/bootstrap_check_python.csv)."""
    _init_worker()
    cfg, hh, parts = _W["cfg"], _W["hh"], _W["parts"]
    counts = household_counts(hh, 1, int(cfg["base_seed"]))
    year, yy1 = hh.keys // 10_000_000, hh.keys % 10_000_000
    path = ROOT / "data" / "derived" / "bootstrap" / "check_counts.csv"
    path.parent.mkdir(parents=True, exist_ok=True)
    pd.DataFrame({"year": year, "yy1": yy1, "count": counts, "tag": spec_tag(cfg)}).to_csv(path, index=False)
    rc, out = counts[hh.row_index], []
    for (s, m), (rows, y, Xb, A, w, start) in parts.items():
        c = rc[rows]
        keep = c > 0
        j = _W["full"][s]
        res = fit_probit(y[keep], np.column_stack([A[keep, j], Xb[keep]]), w[keep] * c[keep])
        out.append({"sample": s, "stat": f"draw1_imp{m}", "value": res.coef[0]})
    pd.DataFrame(out).to_csv(TABLES / "bootstrap_check_python.csv", index=False, float_format="%.10g")
    print(pd.DataFrame(out).to_string(index=False))


# --- the summary table ----------------------------------------------------------------------------------------
def pct(x, q):
    """Stata's default percentile (summarize, detail; _pctile): numpy's averaged inverted CDF."""
    return float(np.percentile(np.asarray(x, float), q, method="averaged_inverted_cdf"))


def summary(draws):
    """Rows (sample, stat, value): spreads and percentiles of the bootstrap distribution."""
    out = []

    def add(sample, stat, value):
        out.append({"sample": sample, "stat": stat, "value": value})
    for s in SAMPLES:
        d = draws[draws["sample"] == s]
        add(s, "draws", len(d))
        for f in ("beta_full", "beta_chosen", "beta_common"):
            add(s, f"{f}_sd", float(d[f].std(ddof=1)))
            add(s, f"{f}_p2.5", pct(d[f], 2.5))
            add(s, f"{f}_p97.5", pct(d[f], 97.5))
        for f in ("lam_sum5", "lam_imp1"):
            for q in (2.5, 50, 97.5):
                add(s, f"{f}_p{q:g}", pct(d[f], q))
        add(s, "share_lambda_below_0", float((d.lam_sum5 < -1e-9).mean()))
        add(s, "share_at_edge", float(d.at_edge.mean()))
    pre, post = (draws[draws["sample"] == s].set_index("draw") for s in ("pre", "post"))
    for f in ("beta_common", "beta_chosen"):
        diff = (post[f] - pre[f]).dropna()
        add("post_minus_pre", f"{f}_sd", float(diff.std(ddof=1)))
        add("post_minus_pre", f"{f}_p2.5", pct(diff, 2.5))
        add("post_minus_pre", f"{f}_p97.5", pct(diff, 97.5))
        add("post_minus_pre", f"{f}_share_below_0", float((diff < 0).mean()))
    return pd.DataFrame(out)


def run_python():
    check = pd.read_csv(TABLES / "bootstrap_check_python.csv")
    path = TABLES / "bootstrap_draws.csv"
    draws = pd.read_csv(path) if path.exists() else None
    same = draws is not None and draws.tag.iloc[0] == spec_tag(load_profile("main"))
    res = pd.concat([summary(draws), check], ignore_index=True) if same else check
    res.to_csv(TABLES / "bootstrap_python.csv", index=False, float_format="%.10g")
    print(res.to_string(index=False))


def run_compare():
    compare_tables(TABLES / "bootstrap.csv", TABLES / "bootstrap_python.csv", KEYS)


def run_table():
    t = pd.read_csv(TABLES / "bootstrap.csv").set_index(KEYS).value
    rep = pd.read_csv(TABLES / "replicate_se.csv").set_index("spec")
    label = {"pooled": "Pooled", "pre": "Before 2008", "post": "After 2008"}
    n = int(t[("pooled", "draws")])
    out = ["<!-- Written by code/02_analysis/18_bootstrap.py from output/tables/bootstrap.csv (Stata). Do not edit by hand. -->", "",
           f"{n} bootstrap draws: households resampled within each wave, the five implicates together, the lambda "
           "search redone in every draw (Step 1.3 rule). Participation probit, main specification. Coefficient = mean "
           "of the five implicates. Percentile intervals (Stata's definition). \"Fixed lambda\": the lambda the full "
           "sample chooses; \"searched\": the lambda each draw chooses, so the interval includes the uncertainty "
           "about lambda. The replicate s.e. (Fed's replicate weights, fixed lambda) is shown for comparison.", "",
           "| Sample | Replicate s.e. | Bootstrap s.d., fixed lambda | 95% interval, fixed lambda | 95% interval, lambda searched | Lambda chosen: median (95% range) | Share of draws with lambda < 0 |",
           "| --- | --- | --- | --- | --- | --- | --- |"]
    for s in SAMPLES:
        g = lambda stat: t[(s, stat)]
        out.append(f"| {label[s]} | {rep.loc[f'participation_{s}', 'se_rep']:.3f} | {g('beta_full_sd'):.3f} | "
                   f"{g('beta_full_p2.5'):.2f} to {g('beta_full_p97.5'):.2f} | {g('beta_chosen_p2.5'):.2f} to {g('beta_chosen_p97.5'):.2f} | "
                   f"{g('lam_sum5_p50'):.1f} ({g('lam_sum5_p2.5'):.1f} to {g('lam_sum5_p97.5'):.1f}) | {g('share_lambda_below_0'):.2f} |")
    g = lambda stat: t[("post_minus_pre", stat)]
    out += ["", "| After minus before 2008 | s.d. | 95% interval | Share of draws below 0 |", "| --- | --- | --- | --- |",
            f"| At one common lambda | {g('beta_common_sd'):.3f} | {g('beta_common_p2.5'):.2f} to {g('beta_common_p97.5'):.2f} | {g('beta_common_share_below_0'):.2f} |",
            f"| Each period at the lambda it chooses in the draw | {g('beta_chosen_sd'):.3f} | {g('beta_chosen_p2.5'):.2f} to {g('beta_chosen_p97.5'):.2f} | {g('beta_chosen_share_below_0'):.2f} |"]
    (TABLES / "bootstrap.md").write_text("\n".join(out) + "\n")
    print("\n".join(out))


if __name__ == "__main__":
    args = sys.argv[1:]
    mode = args[0] if args else ""
    if mode == "run":
        cfg = load_profile("main")
        jobs = int(args[args.index("--jobs") + 1]) if "--jobs" in args else int(cfg["boot_jobs"])
        first, last = 1, int(cfg["boot_draws"])
        if "--draws" in args:
            first, last = (int(x) for x in args[args.index("--draws") + 1].split("-"))
        run(first, last, jobs)
    else:
        {"status": status, "collect": collect, "check": check, "python": run_python, "compare": run_compare,
         "table": run_table}.get(mode, lambda: sys.exit(__doc__))()
