"""Step 1.4, Python part: standard errors from the Fed's replicate weights, and clustered ones.

    python code/02_analysis/17_replicate_se.py replicates [spec ...] [--jobs J] [--reps A-B]
        The replicate fits. For each spec, the estimate on implicate 1 with each of the 999 replicate weights
        -> data/derived/replicates/<tag>/<spec>.csv (<tag>: config.spec_tag), and all specs done so far ->
        output/tables/replicate_draws.csv, which Stata reads. Specs already done are skipped, so the loop can be
        run a spec or two per call; with no spec named, every spec not yet done. --reps A-B does replicates A to
        B only (a spec too slow for one call: the ordered probit); the parts are joined when all are there.
        The replicate weights of implicate 1 are cached in data/derived/replicates/rw_imp1.npz.
    python code/02_analysis/17_replicate_se.py python    the table in Python -> output/tables/replicate_se_python.csv
    python code/02_analysis/17_replicate_se.py compare   Stata's output/tables/replicate_se.csv (17_replicate_se.do)
    python code/02_analysis/17_replicate_se.py table     output/tables/replicate_se.md, from the Stata numbers

Standard errors of each main coefficient, three ways, always over the five implicates:
    model      Rubin's rules with the robust (sandwich) variance of each implicate, as in Steps 1.1 to 1.7
    cluster    the same with variances clustered by wave x five-year birth cohort, year x 5 floor((year-age)/5)
               as in the thesis (archive: RA8_ClusteredSE.do); probit specs only
    replicate  the Fed's recipe (code/lib/replicate.py): the variance of the 999 replicate estimates on
               implicate 1, plus (1 + 1/5) times the variance of the five full-sample estimates. These are the
               main standard errors from Step 1.4 on.
Specs: participation, taxable and retirement participation in each sample at the lambda that sample chooses;
participation before and after 2008 at the pooled lambda (one common lambda, so the two periods can be
compared); the risky share of participants, of all households, and risk tolerance, pooled. The first
rep_check replicates of every spec are re-estimated by Stata (17_replicate_se.do) to check this loop; the
replicate estimates of the five specs of participation are kept for Step 1.9 and Phase 2 (the ratio r of the
plan's power simulation).
"""
import sys
import time
from functools import partial
from pathlib import Path

import numpy as np
import pandas as pd

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "code" / "lib"))
sys.path.insert(0, str(ROOT / "code" / "02_analysis"))

from analysis_data import thesis_design                                # noqa: E402
from compare import compare_tables                                     # noqa: E402
from config import load_profile, spec_tag                              # noqa: E402
from estimate import IMPLICATES, MODELS, sample_mask                   # noqa: E402
from experience import lambda_index                                    # noqa: E402
from lambda_rule import chosen_lambda                                  # noqa: E402
from probit import fit_probit                                          # noqa: E402
from replicate import combine, fit_replicates, load_replicate_weights  # noqa: E402
from rubin import rubin_interval, rubin_scalar                         # noqa: E402

TABLES = ROOT / "output" / "tables"
# spec -> (outcome column, model, sample, (outcome, sample) whose chosen lambda is used, participants only)
SPECS = {f"{o}_{s}": (col, "probit", s, (o, s), False)
         for o, col in (("participation", "stock_participation"), ("taxable", "taxable_participation"),
                        ("retirement", "retirement_participation")) for s in ("pooled", "pre", "post")}
SPECS.update({"participation_pre_common": ("stock_participation", "probit", "pre", ("participation", "pooled"), False),
              "participation_post_common": ("stock_participation", "probit", "post", ("participation", "pooled"), False),
              "risky_share_pooled": ("risky_share", "ols", "pooled", ("risky_share", "pooled"), True),
              "share_all_pooled": ("risky_share", "fracprobit", "pooled", ("share_all", "pooled"), False),
              "risk_tolerance_pooled": ("risktol", "oprobit", "pooled", ("risk_tolerance", "pooled"), False)})
KEYS = ["spec"]
COLUMNS = ["spec", "lambda", "b", "se_model", "se_cluster", "se_rep", "v_rep", "between", "df_rep", "lo_rep",
           "hi_rep", "n_imp1", "n_clusters", "n_rep"]


def folder(cfg):
    return ROOT / "data" / "derived" / "replicates" / spec_tag(cfg)


def load(cfg):
    search = __import__("10_lambda_search")
    df, grids, cols = search.load_with_experience(cfg, python_experience=False,
                                                  outcomes=["risky_share", "risktol", "taxable_participation",
                                                            "retirement_participation"])
    df["cluster_id"] = df.year * 1000 + np.floor((df.year - df.age) / 5) * 5
    return df, cols


def design(df, mask, m, spec, cfg, cols):
    """Rows of implicate m, the outcome, the regressors (experienced return first) and the weights."""
    column, model, sample, (o, s), participants = SPECS[spec]
    lam = chosen_lambda(cfg, o, s)
    d = df[(df.implicate == m) & mask]
    Xb, _, rows = thesis_design(d, cfg["pension_control"])
    assert rows.all()
    if model == "oprobit":
        Xb = Xb[:, :-1]
    X = np.column_stack([d[cols["power"][lambda_index(lam, cfg)]].to_numpy(float), Xb])
    return d, d[column].to_numpy(float), X, d.w.to_numpy(float), lam


def spec_mask(df, spec, cfg):
    column, model, sample, _, participants = SPECS[spec]
    mask = sample_mask(df, sample, cfg)
    return mask & (df.stock_participation == 1) if participants else mask


def replicate_weights_imp1(imp1):
    """Replicate weights of the implicate-1 rows, cached (the raw files take about a minute to read)."""
    cache = ROOT / "data" / "derived" / "replicates" / "rw_imp1.npz"
    keys = imp1.year.to_numpy(np.int64) * 10_000_000 + imp1.yy1.to_numpy(np.int64)
    if cache.exists():
        z = np.load(cache)
        if np.array_equal(z["keys"], keys):
            return z["W"]
    W = load_replicate_weights(imp1.year.to_numpy(), imp1.yy1.to_numpy())
    cache.parent.mkdir(parents=True, exist_ok=True)
    np.savez(cache, keys=keys, W=W)
    return W


def join_parts(out, spec, n_rep):
    """<spec>.csv from its parts <spec>_r<A>-<B>.csv once they cover replicates 1 to n_rep exactly."""
    parts = sorted(out.glob(f"{spec}_r*-*.csv"))
    if not parts:
        return
    d = pd.concat([pd.read_csv(p) for p in parts]).sort_values("r")
    if d.r.tolist() == list(range(1, n_rep + 1)):
        d.to_csv(out / f"{spec}.csv", index=False, float_format="%.12g")


def write_draws(cfg):
    """output/tables/replicate_draws.csv: the replicate estimates of every spec done for this specification."""
    out, frames = folder(cfg), []
    for spec in SPECS:
        if (out / f"{spec}.csv").exists():
            frames.append(pd.read_csv(out / f"{spec}.csv").assign(spec=spec))
    if frames:
        d = pd.concat(frames)[["spec", "r", "estimate"]].assign(tag=spec_tag(cfg))
        d.to_csv(TABLES / "replicate_draws.csv", index=False, float_format="%.12g")


def run_replicates(names, jobs, reps=None):
    cfg = load_profile("main")
    out = folder(cfg)
    out.mkdir(parents=True, exist_ok=True)
    part = "" if reps is None else f"_r{reps[0]}-{reps[1]}"
    todo = [s for s in (names or SPECS) if not (out / f"{s}.csv").exists() and not (out / f"{s}{part}.csv").exists()]
    if not todo:
        print(f"every spec named is done ({out.relative_to(ROOT)})")
        write_draws(cfg)
        return
    df, cols = load(cfg)
    imp1 = df[df.implicate == 1]
    W_all = replicate_weights_imp1(imp1)
    position = pd.Series(np.arange(len(imp1)), index=imp1.index)
    first, last = (1, W_all.shape[1]) if reps is None else reps
    for spec in todo:
        t0 = time.time()
        model = SPECS[spec][1]
        d, y, X, w, lam = design(df, spec_mask(df, spec, cfg), 1, spec, cfg, cols)
        fit = MODELS[model]
        start = fit(y, X, w).coef
        W = W_all[position[d.index].to_numpy(), first - 1:last]
        est = fit_replicates(y, X, W, start, fit=partial(fit, robust=False) if model != "probit" else fit, jobs=jobs)
        pd.DataFrame({"r": np.arange(first, last + 1), "estimate": est}).to_csv(out / f"{spec}{part}.csv", index=False,
                                                                                 float_format="%.12g")
        if part:
            join_parts(out, spec, W_all.shape[1])
        print(f"{spec:26s} lambda {lam:4.1f}  full {start[0]:9.4f}  replicates {first}-{last}: s.d. {est.std(ddof=1):8.4f}"
              f"   {time.time() - t0:5.1f} s", flush=True)
    write_draws(cfg)


def run_python():
    cfg = load_profile("main")
    df, cols = load(cfg)
    out = []
    for spec, (column, model, sample, _, _) in SPECS.items():
        mask = spec_mask(df, spec, cfg)
        b, v_model, v_cluster = [], [], []
        for m in IMPLICATES:
            d, y, X, w, lam = design(df, mask, m, spec, cfg, cols)
            res = MODELS[model](y, X, w, robust=True)
            b.append(res.coef[0])
            v_model.append(res.cov[0, 0])
            if model == "probit":
                v_cluster.append(fit_probit(y, X, w, start=res.coef, cluster=d.cluster_id.to_numpy()).cov[0, 0])
        reps = pd.read_csv(folder(cfg) / f"{spec}.csv").sort_values("r").estimate.to_numpy()
        mod = rubin_scalar(b, v_model)
        clu = rubin_scalar(b, v_cluster) if v_cluster else None
        rep = combine(b, reps)
        lo, hi = rubin_interval(rep)
        d1 = df[(df.implicate == 1) & mask]
        out.append({"spec": spec, "lambda": lam, "b": mod.b, "se_model": mod.se, "se_cluster": clu.se if clu else np.nan,
                    "se_rep": rep.se, "v_rep": rep.within, "between": rep.between, "df_rep": rep.df, "lo_rep": lo,
                    "hi_rep": hi, "n_imp1": len(d1), "n_clusters": d1.cluster_id.nunique() if v_cluster else np.nan,
                    "n_rep": len(reps), **{f"check_r{r}": reps[r - 1] for r in range(1, int(cfg["rep_check"]) + 1)}})
        print(f"{spec}: done", flush=True)
    res = pd.DataFrame(out)
    res.to_csv(TABLES / "replicate_se_python.csv", index=False, float_format="%.10g")
    print(res[COLUMNS[:6]].to_string(index=False, float_format=lambda x: f"{x:.4f}"))


def run_compare():
    compare_tables(TABLES / "replicate_se.csv", TABLES / "replicate_se_python.csv", KEYS, relative=("df_rep",))


def run_table():
    t = pd.read_csv(TABLES / "replicate_se.csv").set_index("spec")
    label = {"pooled": "Pooled", "pre": "Before 2008", "post": "After 2008"}
    out = ["<!-- Written by code/02_analysis/17_replicate_se.py from output/tables/replicate_se.csv (Stata). Do not edit by hand. -->", "",
           "Coefficient on the experienced return and three standard errors, five implicates. Model: Rubin's rules with "
           "the robust variance of each implicate (the standard errors of Steps 1.1 to 1.7). Clustered: the same, "
           "clustered by wave x five-year birth cohort. Replicate: the Fed's 999 replicate weights on implicate 1 plus "
           "(1 + 1/5) times the between-implicate variance; the main standard errors from Step 1.4 on, with their 95% "
           "interval (t distribution, Rubin's degrees of freedom). Ratio: replicate over model.", "",
           "| Outcome | Sample | Lambda | Coefficient | Model s.e. | Clustered s.e. | Replicate s.e. | Ratio | 95% interval (replicate) |",
           "| --- | --- | --- | --- | --- | --- | --- | --- | --- |"]
    for spec, (_, model, sample, (o, s), _) in SPECS.items():
        r = t.loc[spec]
        name = o.replace("_", " ").capitalize() + (" (common lambda)" if spec.endswith("_common") else "")
        clu = "" if np.isnan(r.se_cluster) else f"{r.se_cluster:.3f}"
        out.append(f"| {name} | {label[sample]} | {r['lambda']:.1f} | {r.b:.3f} | {r.se_model:.3f} | {clu} | "
                   f"{r.se_rep:.3f} | {r.se_rep / r.se_model:.2f} | {r.lo_rep:.2f} to {r.hi_rep:.2f} |")
    (TABLES / "replicate_se.md").write_text("\n".join(out) + "\n")
    print("\n".join(out))


if __name__ == "__main__":
    args = sys.argv[1:]
    jobs = int(args[args.index("--jobs") + 1]) if "--jobs" in args else 1
    reps = tuple(int(x) for x in args[args.index("--reps") + 1].split("-")) if "--reps" in args else None
    names = [a for i, a in enumerate(args[1:], 1) if not a.startswith("--") and args[i - 1] not in ("--jobs", "--reps")]
    mode = args[0] if args else ""
    if mode == "replicates":
        if set(names) - set(SPECS):
            sys.exit(f"unknown spec: {sorted(set(names) - set(SPECS))}; specs: {list(SPECS)}")
        run_replicates(names, jobs, reps)
    else:
        {"python": run_python, "compare": run_compare, "table": run_table}.get(mode, lambda: sys.exit(__doc__))()
