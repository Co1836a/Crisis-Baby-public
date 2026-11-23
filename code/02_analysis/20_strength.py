"""Step 2.2, Python part: is the experience effect weaker after 2008, holding the shape of memory fixed?

    python code/02_analysis/20_strength.py replicates [--jobs J] [--budget S]
        The replicate fits (999 on implicate 1 each) of the two-period model at every fixed lambda ->
        output/tables/replicate_draws_two.csv, and of the average marginal effect in each subsample ->
        output/tables/replicate_draws_ame.csv. Done in parts; the next call goes on where the last stopped.
    python code/02_analysis/20_strength.py grid       at every lambda of the grid and in each subsample: the ratio
                                                      of the average marginal effect to the coefficient and the
                                                      spread of the experienced return -> output/tables/strength_grid.csv
    python code/02_analysis/20_strength.py python     the table in Python -> output/tables/strength_python.csv
    python code/02_analysis/20_strength.py compare    Stata's output/tables/strength.csv (20_strength.do)
    python code/02_analysis/20_strength.py table      output/tables/strength.md, from the Stata numbers

Panel fixed. The two-period model of Step 2.1 (common and period-specific age profiles) with the same lambda in
both periods: the lambda the pooled sample chooses, then each of fixed_lambdas (config/config.do). At one lambda
the two slopes are in the same units, and the test of equal strength is the test that their difference is zero
(Rubin's rules; se: robust variances; se_rep, p_rep: the replicate-weight recipe of Step 1.4, the main ones).

Panel standardised. With a different lambda in each period the slopes are in different units, so the periods
are compared by a standardised effect (the calculation behind the thesis's "8.1 points"): the average marginal
effect of the experienced return times the gap between its 90th and 10th percentiles in the period's sample,
    delta   = AME x (p90 - p10 of A)                 the plan's definition (spread)
    delta_w = AME x (p90 - p10 of A - its wave mean)  the same within survey waves (spread_w): the year effects
                                                      absorb differences between waves, so this is the spread
                                                      the slope is estimated from
in the two subsamples of Phase 1, each at the lambda it chooses (item own) and at the pooled choice (item common).
Percentiles are weighted (Stata's _pctile). The spread is treated as a known scale: the standard error of delta
is the spread times that of the average marginal effect.

Panel bootstrap. The fixed-lambda standard errors after 2008 are conditional on a lambda the data do not pin
down (decision 92). For every draw of the Step 1.4 bootstrap (lambda searched in each draw), the standardised
effect is rebuilt as coefficient x ratio(lambda) x spread(lambda), with ratio = AME / coefficient and the spread
taken from the full sample at the lambda the draw chose (strength_grid.csv); the ratio is the weighted mean of
the normal density at the fitted index, which hardly differs between a draw and the full sample. Percentile
intervals and the share of draws in which the standardised effect is smaller after 2008.
"""
import sys
import time
from pathlib import Path

import numpy as np
import pandas as pd

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "code" / "lib"))
sys.path.insert(0, str(ROOT / "code" / "02_analysis"))

import twoperiod as tp                                                   # noqa: E402
from analysis_data import thesis_design                                  # noqa: E402
from compare import compare_tables                                       # noqa: E402
from config import load_profile, spec_tag                                # noqa: E402
from estimate import IMPLICATES, fit_implicates, sample_mask             # noqa: E402
from experience import lambda_grid, lambda_index                         # noqa: E402
from lambda_grid import profile_lambda                                   # noqa: E402
from lambda_rule import chosen_lambda                                    # noqa: E402
from probit import fit_probit                                            # noqa: E402
from replicate import coef_and_ame, fit_replicates                       # noqa: E402
from rubin import rubin_scalar                                           # noqa: E402

TABLES = ROOT / "output" / "tables"
PROFILES = ("common", "period")
PERIODS = ("pre", "post")
KEYS = ["panel", "model", "item", "stat"]
COLUMNS = KEYS + ["lambda", "est", "se", "se_rep", "df_rep", "lo_rep", "hi_rep", "p_rep"]


def fixed_lambdas(cfg):
    """The pooled choice first, then fixed_lambdas of config.do, each once."""
    out = [chosen_lambda(cfg, "participation", "pooled")]
    for lam in (float(x) for x in str(cfg["fixed_lambdas"]).split()):
        if all(abs(lam - o) > 1e-9 for o in out):
            out.append(lam)
    return out


def own_or_common(cfg, item, sample):
    return chosen_lambda(cfg, "participation", "pooled" if item == "common" else sample)


def weighted_percentile(x, w, p):
    """Stata's _pctile with weights: with the values sorted and W_i the running sum of their weights, the first
    value whose W_i exceeds p% of the total weight; the mean of it and the one before if W_{i-1} equals it."""
    x, w = np.asarray(x, float), np.asarray(w, float)
    order = np.argsort(x, kind="stable")
    x, cum = x[order], np.cumsum(w[order])
    target = p / 100 * cum[-1]
    i = int(np.searchsorted(cum, target, side="right"))
    if i > 0 and abs(cum[i - 1] - target) <= 1e-12 * cum[-1]:
        return float((x[i - 1] + x[i]) / 2)
    return float(x[i])


def spreads(a, w, year):
    """p90 - p10 of a, and of a less its weighted mean within each survey wave."""
    a, w, year = np.asarray(a, float), np.asarray(w, float), np.asarray(year)
    within = a.copy()
    for y in np.unique(year):
        m = year == y
        within[m] -= float(w[m] @ a[m]) / w[m].sum()
    gap = lambda v: weighted_percentile(v, w, 90) - weighted_percentile(v, w, 10)
    return gap(a), gap(within)


def ame_file(folder, sample, lam):
    return folder / f"ame_{sample}_{lam:g}.csv"


# --- replicate fits -------------------------------------------------------------------------------------------
def run_replicates(jobs, budget):
    ap, rep17 = __import__("19_age_profiles"), __import__("17_replicate_se")
    cfg = load_profile("main")
    folder = ap.replicate_folder(cfg)
    folder.mkdir(parents=True, exist_ok=True)
    t0 = time.time()
    clock = lambda: time.time() - t0
    two = [(profile, lam, lam) for lam in fixed_lambdas(cfg) for profile in PROFILES]
    ame = list(dict.fromkeys((s, own_or_common(cfg, item, s)) for item in ("own", "common") for s in PERIODS))
    todo_two = [s for s in two if not (folder / f"{tp.spec_name(*s)}.csv").exists()]
    todo_ame = [s for s in ame if not ame_file(folder, *s).exists()]
    if todo_two or todo_ame:
        df, a_cols = ap.load(cfg)
        imp1 = df[df.implicate == 1]
        W = rep17.replicate_weights_imp1(imp1)
        position = pd.Series(np.arange(len(imp1)), index=imp1.index)
        for sample, lam in todo_ame:
            if budget is not None and clock() > budget:
                break
            d = imp1[sample_mask(imp1, sample, cfg)]
            Xb, _, rows = thesis_design(d, cfg["pension_control"])
            assert rows.all()
            X = np.column_stack([d[a_cols[lambda_index(lam, cfg)]].to_numpy(float), Xb])
            y, w = d.stock_participation.to_numpy(float), d.w.to_numpy(float)
            est = fit_replicates(y, X, W[position[d.index].to_numpy()], fit_probit(y, X, w).coef, stat=coef_and_ame, jobs=jobs)
            pd.DataFrame({"sample": sample, "lambda": lam, "r": np.arange(1, len(est) + 1), "b": est[:, 0],
                          "ame": est[:, 1]}).to_csv(ame_file(folder, sample, lam), index=False, float_format="%.12g")
            print(f"ame {sample} lambda {lam:g}: done   ({clock():.0f} s)", flush=True)
        for spec in todo_two:
            if not tp.replicate_two(df, cfg, a_cols, W, *spec, cfg["pension_control"], folder, jobs=jobs, budget=budget,
                                    clock=clock, log=lambda m: print(f"{m}   ({clock():.0f} s)", flush=True)):
                break
    tp.write_draws_two(folder, spec_tag(cfg), TABLES / "replicate_draws_two.csv")
    files = [ame_file(folder, *s) for s in ame if ame_file(folder, *s).exists()]
    if files:
        pd.concat([pd.read_csv(f) for f in files]).assign(tag=spec_tag(cfg)).to_csv(TABLES / "replicate_draws_ame.csv", index=False,
                                                                                    float_format="%.12g")
    left = ([tp.spec_name(*s) for s in two if not (folder / f"{tp.spec_name(*s)}.csv").exists()]
            + [ame_file(folder, *s).stem for s in ame if not ame_file(folder, *s).exists()])
    print("every spec is done" if not left else f"not yet done: {left}", flush=True)


# --- the grid of ratios and spreads ---------------------------------------------------------------------------
def run_grid():
    ap = __import__("19_age_profiles")
    cfg = load_profile("main")
    df, a_cols = ap.load(cfg)
    grid = lambda_grid(cfg)
    out = []
    for s in PERIODS:
        mask = sample_mask(df, s, cfg)
        ratio, spread = np.empty((5, len(grid))), np.empty((5, len(grid), 2))
        for i, m in enumerate(IMPLICATES):
            d = df[(df.implicate == m) & mask]
            Xb, _, rows = thesis_design(d, cfg["pension_control"])
            assert rows.all()
            A, w, y = d[a_cols].to_numpy(float), d.w.to_numpy(float), d.stock_participation.to_numpy(float)
            prof = profile_lambda(y, Xb, A, w)
            for j in range(len(grid)):
                xb = np.column_stack([A[:, j], Xb]) @ prof.coef[j]
                ratio[i, j] = float(w @ np.exp(-0.5 * xb * xb)) / np.sqrt(2 * np.pi) / w.sum()
                spread[i, j] = spreads(A[:, j], w, d.year.to_numpy())
        for j, lam in enumerate(grid):
            out.append({"sample": s, "lambda": round(float(lam), 10), "ratio": ratio[:, j].mean(),
                        "spread": spread[:, j, 0].mean(), "spread_w": spread[:, j, 1].mean()})
        print(f"{s}: done", flush=True)
    pd.DataFrame(out).assign(tag=spec_tag(cfg)).to_csv(TABLES / "strength_grid.csv", index=False, float_format="%.10g")


# --- the table ------------------------------------------------------------------------------------------------
def pct(x, q):
    """Stata's default percentile (_pctile): numpy's averaged inverted CDF."""
    return float(np.percentile(np.asarray(x, float), q, method="averaged_inverted_cdf"))


def bootstrap_effects(cfg):
    """Standardised effect in each bootstrap draw and period: coefficient at the lambda the draw chose x the
    full-sample ratio and spread at that lambda. Returns a frame indexed by draw: delta_pre, delta_post,
    delta_w_pre, delta_w_post."""
    tag = spec_tag(cfg)
    draws, grid = pd.read_csv(TABLES / "bootstrap_draws.csv"), pd.read_csv(TABLES / "strength_grid.csv")
    if draws.tag.iloc[0] != tag or grid.tag.iloc[0] != tag:
        raise RuntimeError("bootstrap_draws.csv or strength_grid.csv is from another specification: rerun them")
    key = lambda lam: (lam * 10).round().astype(int)
    d = draws[draws["sample"].isin(PERIODS)].assign(lam10=lambda x: key(x.lam_sum5))
    d = d.merge(grid.assign(lam10=key(grid["lambda"]))[["sample", "lam10", "ratio", "spread", "spread_w"]],
                on=["sample", "lam10"], how="left", validate="many_to_one")
    assert not d.ratio.isna().any()
    d["delta"], d["delta_w"] = d.beta_chosen * d.ratio * d.spread, d.beta_chosen * d.ratio * d.spread_w
    wide = d.pivot(index="draw", columns="sample", values=["delta", "delta_w"])
    wide.columns = [f"{a}_{b}" for a, b in wide.columns]
    return wide


def run_python():
    ap = __import__("19_age_profiles")
    cfg = load_profile("main")
    pension = cfg["pension_control"]
    df, a_cols = ap.load(cfg)
    folder = ap.replicate_folder(cfg)
    K = int(cfg["rep_check"])
    out = []

    def add(panel, model, item, stat, lam, est, **more):
        out.append({"panel": panel, "model": model, "item": item, "stat": stat, "lambda": lam, "est": est, **more})

    # fixed: the two-period model with the same lambda in both periods
    for i, lam in enumerate(fixed_lambdas(cfg)):
        item = "pooled" if i == 0 else f"fixed{[float(x) for x in str(cfg['fixed_lambdas']).split()].index(lam) + 1}"
        for profile in PROFILES:
            fits = tp.fit_two(df, cfg, a_cols, lam, lam, profile, pension)
            reps = tp.read_draws_two(folder, profile, lam, lam)
            b = np.array([f.coef[:2] for f in fits])
            for j, stat in enumerate(("b_pre", "b_post")):
                add("fixed", profile, item, stat, lam, b[:, j].mean(), se=rubin_scalar(b[:, j], [f.cov[j, j] for f in fits]).se,
                    **ap.with_replicates(b[:, j], reps[:, j]))
            diff = b[:, 1] - b[:, 0]
            vdiff = [f.cov[0, 0] + f.cov[1, 1] - 2 * f.cov[0, 1] for f in fits]
            add("fixed", profile, item, "diff", lam, diff.mean(), se=rubin_scalar(diff, vdiff).se,
                **ap.with_replicates(diff, reps[:, 1] - reps[:, 0]))
        print(f"fixed lambda {lam:g}: done", flush=True)

    # standardised: the two subsamples
    for item in ("own", "common"):
        per = {}
        for s in PERIODS:
            lam = own_or_common(cfg, item, s)
            A = a_cols[lambda_index(lam, cfg)]
            mask = sample_mask(df, s, cfg)
            fits = fit_implicates(df, mask, [A], pension=pension, ame=True)
            sp = np.array([spreads(d[A], d.w, d.year) for d in (df[(df.implicate == m) & mask] for m in IMPLICATES)])
            reps = pd.read_csv(ame_file(folder, s, lam)).sort_values("r").ame.to_numpy()
            ame, var = np.array([f.ame for f in fits]), np.array([f.ame_var for f in fits])
            add("standardised", "split", item, f"ame_{s}", lam, ame.mean(), se=rubin_scalar(ame, var).se, **ap.with_replicates(ame, reps))
            for j, name in enumerate(("delta", "delta_w")):
                add("standardised", "split", item, f"{'spread' if j == 0 else 'spread_w'}_{s}", lam, sp[:, j].mean())
                per[(name, s)] = (ame * sp[:, j], var * sp[:, j] ** 2, reps * sp[0, j])
                add("standardised", "split", item, f"{name}_{s}", lam, per[(name, s)][0].mean(),
                    se=rubin_scalar(per[(name, s)][0], per[(name, s)][1]).se, **ap.with_replicates(per[(name, s)][0], per[(name, s)][2]))
            for r in range(K):
                add("standardised", "split", item, f"check_ame_{s}_r{r + 1}", lam, reps[r])
        for name in ("delta", "delta_w"):
            (e0, v0, r0), (e1, v1, r1) = per[(name, "pre")], per[(name, "post")]
            add("standardised", "split", item, f"{name}_diff", np.nan, (e1 - e0).mean(), se=rubin_scalar(e1 - e0, v1 + v0).se,
                **ap.with_replicates(e1 - e0, r1 - r0))
        print(f"standardised effect, {item} lambda: done", flush=True)

    # bootstrap: the lambda searched in every draw
    w = bootstrap_effects(cfg)
    for name in ("delta", "delta_w"):
        for s in PERIODS:
            for q in (2.5, 97.5):
                add("bootstrap", "split", "search", f"{name}_{s}_p{q:g}", np.nan, pct(w[f"{name}_{s}"], q))
        diff = w[f"{name}_post"] - w[f"{name}_pre"]
        for q in (2.5, 97.5):
            add("bootstrap", "split", "search", f"{name}_diff_p{q:g}", np.nan, pct(diff, q))
        add("bootstrap", "split", "search", f"{name}_diff_share_below_0", np.nan, float((diff < 0).mean()))
    add("bootstrap", "split", "search", "draws", np.nan, len(w))
    res = pd.DataFrame(out, columns=COLUMNS)
    res.to_csv(TABLES / "strength_python.csv", index=False, float_format="%.10g")
    print(res[~res.stat.str.startswith("check")].to_string(index=False, float_format=lambda x: f"{x:.4f}"))


def run_compare():
    compare_tables(TABLES / "strength.csv", TABLES / "strength_python.csv", KEYS, relative=("df_rep",))


def run_table():
    cfg = load_profile("main")
    t = pd.read_csv(TABLES / "strength.csv").set_index(KEYS)
    boot = pd.read_csv(TABLES / "bootstrap.csv").set_index(["sample", "stat"]).value
    name = {"common": "Common", "period": "Period-specific"}
    label = {"pre": "Before 2008", "post": "After 2008"}
    est = lambda r: f"{r.est:.3f} ({r.se_rep:.3f})"
    pts = lambda r: f"{100 * r.est:.1f} ({100 * r.se_rep:.1f})"
    out = ["<!-- Written by code/02_analysis/20_strength.py from output/tables/strength.csv (Stata). Do not edit by hand. -->", "",
           f"Participation, main specification (`{cfg['pension_control']}`). Five implicates; standard errors in parentheses "
           "and p-values from the Fed's replicate weights (Step 1.4 recipe).", "",
           "**Strength at a fixed lambda.** The two-period model of Step 2.1 with the same lambda in both periods, so that the "
           "two slopes are in the same units. p: test that they are equal. First row: the lambda the pooled sample chooses.", "",
           "| Lambda | Age profile | Before 2008 | After 2008 | After minus before | t | p | 95% interval of the difference |",
           "| --- | --- | --- | --- | --- | --- | --- | --- |"]
    items = [i for i in dict.fromkeys(t.loc["fixed"].index.get_level_values("item"))]
    for item in items:
        for model in PROFILES:
            g = lambda stat: t.loc[("fixed", model, item, stat)]
            d = g("diff")
            out.append(f"| {d['lambda']:.1f}{' (pooled choice)' if item == 'pooled' else ''} | {name[model]} | {est(g('b_pre'))} | "
                       f"{est(g('b_post'))} | {est(d)} | {d.est / d.se_rep:.2f} | {d.p_rep:.3f} | {d.lo_rep:.2f} to {d.hi_rep:.2f} |")
    out += ["", "**Standardised effect.** The two subsamples of Phase 1. Average marginal effect of the experienced return times the "
            "gap between its 90th and 10th percentiles in the period's sample, in percentage points of participation: the "
            "difference in participation between a household at the 90th and one at the 10th percentile of experience. "
            "\"Within waves\": the same with the experienced return measured from its mean in the survey wave, which is the "
            "variation the slope is estimated from (year effects absorb the rest). The spread is treated as a known scale.", "",
            "| Lambda | Period | Average marginal effect | Spread, p90 - p10 | Standardised effect, points | Spread within waves | "
            "Standardised effect within waves, points |", "| --- | --- | --- | --- | --- | --- | --- |"]
    for item, what in (("own", "its own"), ("common", "pooled choice")):
        g = lambda stat: t.loc[("standardised", "split", item, stat)]
        for s in PERIODS:
            out.append(f"| {g(f'ame_{s}')['lambda']:.1f} ({what}) | {label[s]} | {est(g(f'ame_{s}'))} | {g(f'spread_{s}').est:.4f} | "
                       f"{pts(g(f'delta_{s}'))} | {g(f'spread_w_{s}').est:.4f} | {pts(g(f'delta_w_{s}'))} |")
        d, dw = g("delta_diff"), g("delta_w_diff")
        out.append(f"| | After minus before | | | {pts(d)}, p = {d.p_rep:.3f} | | {pts(dw)}, p = {dw.p_rep:.3f} |")
    g = lambda stat: 100 * t.loc[("bootstrap", "split", "search", stat)].est
    n = t.loc[("bootstrap", "split", "search", "draws")].est
    out += ["", f"**With the lambda searched in every bootstrap draw** ({n:.0f} draws of Step 1.4; each period at the lambda the "
            "draw chooses; standardised effect = coefficient x full-sample ratio of marginal effect to coefficient x full-sample "
            "spread, both at that lambda). 95% percentile intervals, in points. The standard errors in the table above hold "
            "lambda fixed and so understate the uncertainty after 2008.", "",
            "| | Before 2008 | After 2008 | After minus before | Share of draws with a smaller effect after 2008 |",
            "| --- | --- | --- | --- | --- |"]
    for nm, lab in (("delta", "Standardised effect"), ("delta_w", "Standardised effect within waves")):
        out.append(f"| {lab} | {g(f'{nm}_pre_p2.5'):.1f} to {g(f'{nm}_pre_p97.5'):.1f} | {g(f'{nm}_post_p2.5'):.1f} to "
                   f"{g(f'{nm}_post_p97.5'):.1f} | {g(f'{nm}_diff_p2.5'):.1f} to {g(f'{nm}_diff_p97.5'):.1f} | "
                   f"{g(f'{nm}_diff_share_below_0') / 100:.3f} |")
    b = lambda s, stat: boot[(s, stat)]
    out += ["", "For comparison, the coefficients themselves in the same draws (`output/tables/bootstrap.md`): after minus before "
            f"{b('post_minus_pre', 'beta_common_p2.5'):.2f} to {b('post_minus_pre', 'beta_common_p97.5'):.2f} at one common lambda "
            f"({b('post_minus_pre', 'beta_common_share_below_0'):.3f} of draws below zero) and "
            f"{b('post_minus_pre', 'beta_chosen_p2.5'):.2f} to {b('post_minus_pre', 'beta_chosen_p97.5'):.2f} with each period's own "
            f"lambda ({b('post_minus_pre', 'beta_chosen_share_below_0'):.3f}), where the two coefficients are in different units."]
    (TABLES / "strength.md").write_text("\n".join(out) + "\n")
    print("\n".join(out))


if __name__ == "__main__":
    args = sys.argv[1:]
    mode = args[0] if args else ""
    if mode == "replicates":
        jobs = int(args[args.index("--jobs") + 1]) if "--jobs" in args else 1
        budget = float(args[args.index("--budget") + 1]) if "--budget" in args else None
        run_replicates(jobs, budget)
    else:
        {"grid": run_grid, "python": run_python, "compare": run_compare, "table": run_table}.get(mode, lambda: sys.exit(__doc__))()
