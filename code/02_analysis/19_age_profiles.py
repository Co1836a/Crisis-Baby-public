"""Step 2.1, Python part: period-specific age profiles against the common profile.

    python code/02_analysis/19_age_profiles.py search [profile ...]
        The pair (lambda before 2008, lambda after 2008) that each two-period model chooses, by alternating the
        two grid searches (code/lib/twoperiod.py) -> rows `two_<profile>` (samples pre and post) of
        output/tables/lambda_choice.csv and lambda_profile.csv. Finished searches are kept in
        data/derived/phase2/<tag>/, so a call cut short goes on where it stopped.
    python code/02_analysis/19_age_profiles.py replicates [--jobs J] [--budget S]
        The replicate fits of every row of the table (999 on implicate 1 each) -> data/derived/replicates/<tag>/
        and output/tables/replicate_draws_two.csv, which Stata reads. Done in parts; with --budget S no new part
        is started after S seconds, and the next call goes on.
    python code/02_analysis/19_age_profiles.py python    the table in Python -> output/tables/age_profiles_python.csv
    python code/02_analysis/19_age_profiles.py compare   Stata's output/tables/age_profiles.csv (19_age_profiles.do)
    python code/02_analysis/19_age_profiles.py table     output/tables/age_profiles.md, from the Stata numbers

The model (plan Step 2.1): one probit on the pooled sample with a slope on the experienced return before 2008
and another after, common control coefficients and year effects, and an age profile that is
    common   the same age dummies in both periods
    tilt     the same dummies plus a linear tilt in age after 2008
    period   separate age dummies after 2008
    split    two separate probits (Phase 1): every coefficient differs by period
Each at three settings of lambda (column lambdas):
    common   the choice of the pooled sample in both periods: the two slopes are then in the same units
    periods  each period at the lambda its own subsample chooses (the Phase 1 choices): the same pair in every
             model, so that only the age profile differs between the rows
    own      the pair the model itself chooses (the search mode; split: the same as periods)
Standard errors: Rubin's
rules with the robust variance (se), and the replicate-weight recipe of Step 1.4 (se_rep, the main ones).
For the period model, the joint test that the age profile did not move after 2008 (D1 of Step 1.1, robust
variances); for the tilt model, the tilt itself.
"""
import sys
import time
from pathlib import Path

import numpy as np
import pandas as pd
from scipy.stats import t as t_dist

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "code" / "lib"))
sys.path.insert(0, str(ROOT / "code" / "02_analysis"))

import twoperiod as tp                                                   # noqa: E402
from compare import compare_tables                                       # noqa: E402
from config import load_profile, spec_tag                                # noqa: E402
from estimate import fit_implicates, sample_mask                         # noqa: E402
from experience import lambda_grid, lambda_index                         # noqa: E402
from lambda_rule import chosen_lambda                                    # noqa: E402
from replicate import combine                                            # noqa: E402
from rubin import rubin_interval, rubin_scalar, rubin_wald               # noqa: E402

TABLES = ROOT / "output" / "tables"
MODELS = list(tp.PROFILES) + ["split"]
LAMBDA_SETS = ("common", "periods", "own")
KEYS = ["model", "lambdas", "stat"]
COLUMNS = KEYS + ["lambda_pre", "lambda_post", "est", "se", "se_rep", "df_rep", "lo_rep", "hi_rep", "p_rep", "df1",
                  "df2", "p"]
CUTOFF = 1.92


def load(cfg):
    search = __import__("10_lambda_search")
    df, grids, cols = search.load_with_experience(cfg, python_experience=False, outcomes=["stock_participation"])
    return df, cols["power"]


def lambda_pair(cfg, model, which):
    """(lambda before 2008, lambda after 2008) of a row: `common` = the pooled choice in both periods;
    `periods` = the choices of the two subsamples; `own` = the pair the model chooses (split: as periods)."""
    if which not in LAMBDA_SETS:
        raise ValueError(f"lambdas must be one of {LAMBDA_SETS}")
    if which == "common":
        lam = chosen_lambda(cfg, "participation", "pooled")
        return lam, lam
    outcome = "participation" if model == "split" or which == "periods" else f"two_{model}"
    return chosen_lambda(cfg, outcome, "pre"), chosen_lambda(cfg, outcome, "post")


def check_search(cfg):
    """Stops if the pair of a two-period model in lambda_choice.csv is not the result of the search kept for
    this specification (data/derived/phase2/<tag>/): after a change of switch, control or grid the search
    mode must be rerun, as the searches of 10_lambda_search.py are."""
    grid = lambda_grid(cfg)
    for profile in tp.PROFILES:
        cache = load_cache(cache_path(cfg, profile))
        lam_pre, lam_post = lambda_pair(cfg, profile, "own")
        for coordinate, other, mine in (("pre", lam_post, lam_pre), ("post", lam_pre, lam_post)):
            key = (coordinate, round(other, 6))
            if key not in cache or abs(grid[int(np.argmax(cache[key][0].sum(axis=0)))] - mine) > 1e-9:
                raise RuntimeError(f"two_{profile}: lambda_choice.csv does not hold the search of this specification; "
                                   "run 19_age_profiles.py search")


def replicate_folder(cfg):
    return ROOT / "data" / "derived" / "replicates" / spec_tag(cfg)


# --- the lambda pair of each two-period model -----------------------------------------------------------------
def cache_path(cfg, profile):
    return ROOT / "data" / "derived" / "phase2" / spec_tag(cfg) / f"search_{profile}.npz"


def load_cache(path):
    if not path.exists():
        return {}
    z = np.load(path)
    return {(k.split("|")[0], float(k.split("|")[1])): tuple(z[k]) for k in z.files}


def save_cache(path, cache):
    path.parent.mkdir(parents=True, exist_ok=True)
    np.savez(path, **{f"{c}|{o:.6f}": np.array(v) for (c, o), v in cache.items()})


def replace_rows(path, new, outcomes):
    """The file with the rows of `outcomes` replaced by `new` (other rows and their order kept)."""
    old = pd.read_csv(path)
    pd.concat([old[~old.outcome.isin(outcomes)], new], ignore_index=True).to_csv(path, index=False, float_format="%.10g")


def run_search(profiles):
    cfg = load_profile("main")
    df, a_cols = load(cfg)
    grid = lambda_grid(cfg)
    start = (chosen_lambda(cfg, "participation", "pre"), chosen_lambda(cfg, "participation", "post"))
    for profile in profiles or tp.PROFILES:
        path = cache_path(cfg, profile)
        cache = load_cache(path)

        def log(message, cache=cache, path=path):
            save_cache(path, cache)
            print(message, flush=True)
        t0 = time.time()
        lam_pre, lam_post, cache = tp.search_two(df, cfg, a_cols, profile, cfg["pension_control"], start, cache=cache, log=log)
        save_cache(path, cache)
        outcome = f"two_{profile}"
        profiles_rows, choice_rows = [], []
        for sample, other, column in (("pre", lam_post, 1), ("post", lam_pre, 2)):
            ll, b = cache[(sample, other)][0], cache[(sample, other)][column]
            total = ll.sum(axis=0)
            j = int(np.argmax(total))
            assert abs(grid[j] - (lam_pre if sample == "pre" else lam_post)) < 1e-9
            for i, par in enumerate(grid):
                profiles_rows.append({"form": "power", "outcome": outcome, "sample": sample, "param": round(float(par), 10),
                                      **{f"ll_{m}": ll[m - 1, i] for m in tp.IMPLICATES}, "ll_sum5": total[i],
                                      "beta_mean5": b[:, i].mean()})
            choice_rows.append({"form": "power", "outcome": outcome, "sample": sample, "rule": "sum5",
                                "param": round(float(grid[j]), 10), "at_grid_edge": int(j in (0, len(grid) - 1)),
                                "ll_imp1": ll[0, j], "ll_sum5": total[j]})
        replace_rows(TABLES / "lambda_profile.csv", pd.DataFrame(profiles_rows), [outcome])
        replace_rows(TABLES / "lambda_choice.csv", pd.DataFrame(choice_rows), [outcome])
        print(f"{outcome}: lambda {lam_pre:.1f} before 2008, {lam_post:.1f} after   ({len(cache)} searches, "
              f"{time.time() - t0:.0f} s in this call)", flush=True)


# --- replicate fits -------------------------------------------------------------------------------------------
def replicate_specs(cfg):
    """(profile, lambda_pre, lambda_post) of every two-period row of the table, each once."""
    specs = []
    for profile in tp.PROFILES:
        for which in LAMBDA_SETS:
            spec = (profile, *lambda_pair(cfg, profile, which))
            if spec not in specs:
                specs.append(spec)
    return specs


def run_replicates(specs, jobs, budget):
    rep17 = __import__("17_replicate_se")
    cfg = load_profile("main")
    folder = replicate_folder(cfg)
    folder.mkdir(parents=True, exist_ok=True)
    t0 = time.time()
    clock = lambda: time.time() - t0
    todo = [s for s in specs if not (folder / f"{tp.spec_name(*s)}.csv").exists()]
    if todo:
        df, a_cols = load(cfg)
        W = rep17.replicate_weights_imp1(df[df.implicate == 1])
        for spec in todo:
            done = tp.replicate_two(df, cfg, a_cols, W, *spec, cfg["pension_control"], folder, jobs=jobs, budget=budget,
                                    clock=clock, log=lambda m: print(f"{m}   ({clock():.0f} s)", flush=True))
            if not done:
                break
    left = [tp.spec_name(*s) for s in specs if not (folder / f"{tp.spec_name(*s)}.csv").exists()]
    tp.write_draws_two(folder, spec_tag(cfg), TABLES / "replicate_draws_two.csv")
    print("every spec is done" if not left else f"not yet done: {left}", flush=True)


# --- the table ------------------------------------------------------------------------------------------------
def with_replicates(full, reps):
    """Row fields from the five full-sample estimates and the replicate estimates (Step 1.4 recipe)."""
    c = combine(full, reps)
    lo, hi = rubin_interval(c)
    return {"se_rep": c.se, "df_rep": c.df, "lo_rep": lo, "hi_rep": hi, "p_rep": float(2 * t_dist.sf(abs(c.b / c.se), c.df))}


def run_python():
    cfg = load_profile("main")
    if cfg["lambda_rule"] == "sum5":
        check_search(cfg)
    pension = cfg["pension_control"]
    df, a_cols = load(cfg)
    folder = replicate_folder(cfg)
    K = int(cfg["rep_check"])
    out = []

    def add(model, which, stat, pair, est, **more):
        out.append({"model": model, "lambdas": which, "stat": stat, "lambda_pre": pair[0], "lambda_post": pair[1],
                    "est": est, **more})

    def slopes(model, which, pair, b, v, vdiff, reps, ll, k, checks=True):
        """b, v: (5, 2) estimates and variances of the two slopes; vdiff (5,): variance of their difference.
        checks: also list the first rep_check replicate estimates, which Stata re-estimates."""
        for j, stat in enumerate(("b_pre", "b_post")):
            add(model, which, stat, pair, b[:, j].mean(), se=rubin_scalar(b[:, j], v[:, j]).se, **with_replicates(b[:, j], reps[:, j]))
        diff = b[:, 1] - b[:, 0]
        add(model, which, "diff", pair, diff.mean(), se=rubin_scalar(diff, vdiff).se, **with_replicates(diff, reps[:, 1] - reps[:, 0]))
        add(model, which, "ll_mean5", pair, ll)
        add(model, which, "k", pair, k)
        for r in range(K if checks else 0):
            add(model, which, f"check_pre_r{r + 1}", pair, reps[r, 0])
            add(model, which, f"check_post_r{r + 1}", pair, reps[r, 1])

    for which in LAMBDA_SETS:
        for profile in tp.PROFILES:
            pair = lambda_pair(cfg, profile, which)
            fits = tp.fit_two(df, cfg, a_cols, *pair, profile, pension)
            b = np.array([f.coef[:2] for f in fits])
            v = np.array([np.diag(f.cov)[:2] for f in fits])
            vdiff = np.array([f.cov[0, 0] + f.cov[1, 1] - 2 * f.cov[0, 1] for f in fits])
            slopes(profile, which, pair, b, v, vdiff, tp.read_draws_two(folder, profile, *pair),
                   float(np.mean([f.loglik for f in fits])), len(fits[0].coef))
            names = fits[0].names
            terms = [i for i, n in enumerate(names) if n.startswith("agepost_") or n == "age_tilt_post"]
            if profile == "tilt":
                (i,) = terms
                c = rubin_scalar([f.coef[i] for f in fits], [f.cov[i, i] for f in fits])
                add(profile, which, "tilt", pair, c.b, se=c.se)
            if profile == "period":
                w = rubin_wald(np.array([f.coef[terms] for f in fits]), np.array([f.cov[np.ix_(terms, terms)] for f in fits]))
                add(profile, which, "shift_F", pair, w.stat, df1=w.k, df2=w.df, p=w.p)
            print(f"{profile}, {which} lambda: done", flush=True)
        # split: the two subsamples of Phase 1
        pair = lambda_pair(cfg, "split", which)
        b, v, ll, k, reps = np.empty((5, 2)), np.empty((5, 2)), 0.0, 0, []
        for j, (s, lam) in enumerate(zip(("pre", "post"), pair)):
            fits = fit_implicates(df, sample_mask(df, s, cfg), [a_cols[lambda_index(lam, cfg)]], pension=pension)
            b[:, j], v[:, j] = [f.coef[0] for f in fits], [f.cov[0, 0] for f in fits]
            ll += float(np.mean([f.loglik for f in fits]))
            k += len(fits[0].all_coef)
            spec = f"participation_{s}" + ("_common" if which == "common" else "")      # the specs of Step 1.4
            reps.append(pd.read_csv(folder / f"{spec}.csv").sort_values("r").estimate.to_numpy())
        slopes("split", which, pair, b, v, v.sum(axis=1), np.column_stack(reps), ll, k, checks=False)   # checked in Step 1.4
        print(f"split, {which} lambda: done", flush=True)
    res = pd.DataFrame(out, columns=COLUMNS)
    res.to_csv(TABLES / "age_profiles_python.csv", index=False, float_format="%.10g")
    print(res[~res.stat.str.startswith("check")].to_string(index=False, float_format=lambda x: f"{x:.4f}"))


def run_compare():
    compare_tables(TABLES / "age_profiles.csv", TABLES / "age_profiles_python.csv", KEYS, relative=("df_rep", "df2"))


def run_table():
    cfg = load_profile("main")
    intervals = __import__("13_lambda_rule").intervals
    t = pd.read_csv(TABLES / "age_profiles.csv").set_index(KEYS)
    boot = pd.read_csv(TABLES / "bootstrap.csv").set_index(["sample", "stat"]).value
    prof = pd.read_csv(TABLES / "lambda_profile.csv")
    name = {"common": "Common", "tilt": "Common plus a linear tilt after 2008", "period": "Period-specific",
            "split": "Period-specific, and every control coefficient too (two subsamples)"}
    setting = {"common": "One common lambda (the pooled choice)", "periods": "Each period at the lambda its subsample chooses",
               "own": "The pair each model chooses itself"}
    est = lambda r: f"{r.est:.3f} ({r.se_rep:.3f})"
    out = ["<!-- Written by code/02_analysis/19_age_profiles.py from output/tables/age_profiles.csv (Stata). Do not edit by hand. -->", "",
           f"Participation probit, main specification (`{cfg['pension_control']}`), pooled sample: one slope on the experienced "
           "return before 2008 and one after, with the age profile named in each row. Five implicates; standard errors "
           "in parentheses from the Fed's replicate weights (Step 1.4 recipe); p: test that the two slopes are equal. "
           "Robust s.e.: Rubin's rules with the sandwich variance, for the difference. Log-likelihood: mean of the five "
           "implicates, weights averaging one. Slopes at different lambdas are in different units: compare the periods "
           "in the first block.", "",
           "| Lambda before, after | Age profile | Before 2008 | After 2008 | After minus before | p | Robust s.e. | Log-likelihood | Parameters |",
           "| --- | --- | --- | --- | --- | --- | --- | --- | --- |"]
    for which in LAMBDA_SETS:
        out.append(f"| **{setting[which]}** | | | | | | | | |")
        for model in MODELS:
            g = lambda stat: t.loc[(model, which, stat)]
            d = g("diff")
            if which == "own" and (d.lambda_pre, d.lambda_post) == tuple(t.loc[(model, "periods", "diff")][["lambda_pre", "lambda_post"]]):
                out.append(f"| {d.lambda_pre:.1f}, {d.lambda_post:.1f} | {name[model]} | as in the block above | | | | | | |")
                continue
            out.append(f"| {d.lambda_pre:.1f}, {d.lambda_post:.1f} | {name[model]} | {est(g('b_pre'))} | {est(g('b_post'))} | {est(d)} | "
                       f"{d.p_rep:.3f} | {d.se:.3f} | {g('ll_mean5').est:.2f} | {g('k').est:.0f} |")
    out += ["", "**Did the age profile move after 2008?** The tilt: change after 2008 in the slope of the age profile, in probit "
            "index units per ten years of age (negative: after 2008 the old participate less, relative to the young, than "
            "before). The joint test: all post-2008 age dummies of the period-specific model are zero (D1 statistic over the "
            "five implicates). Both with robust variances.", "",
            "| Lambda before, after | Tilt per ten years of age | t | Joint test of the post-2008 age dummies |", "| --- | --- | --- | --- |"]
    for which in LAMBDA_SETS:
        tilt, f = t.loc[("tilt", which, "tilt")], t.loc[("period", which, "shift_F")]
        out.append(f"| {tilt.lambda_pre:.1f}, {tilt.lambda_post:.1f} ({which}) | {tilt.est:.4f} ({tilt.se:.4f}) | {tilt.est / tilt.se:.2f} | "
                   f"F({f.df1:.0f}, {f.df2:.0f}) = {f.est:.2f}, p = {f.p:.2f}; lambdas {f.lambda_pre:.1f}, {f.lambda_post:.1f} |")
    out += ["", "**The lambda pair each two-period model chooses** (alternating grid searches; log-likelihood summed over the five "
            "implicates). \"Within 1.92\": grid values of one period's lambda, the other's held at its choice, whose "
            "log-likelihood (mean of five implicates) is within 1.92 of the best; a rough 95% set, not a test.", "",
            "| Age profile | Lambda before 2008 | Within 1.92 | Lambda after 2008 | Within 1.92 |", "| --- | --- | --- | --- | --- |"]
    for profile in tp.PROFILES:
        cells = []
        for s in ("pre", "post"):
            q = prof[(prof.outcome == f"two_{profile}") & (prof["sample"] == s)].sort_values("param")
            lam, m = q.param.to_numpy(), q.ll_sum5.to_numpy() / 5
            j = int(np.argmax(m))
            cells += [f"{lam[j]:.1f}", intervals(lam, m >= m[j] - CUTOFF)]
        out.append(f"| {name[profile]} | " + " | ".join(cells) + " |")
    b = lambda s, stat: boot[(s, stat)]
    out += ["", "**Read with the bootstrap of Step 1.4.** Every standard error above holds lambda fixed. After 2008 the data do not "
            "pin lambda down: with the search redone in each of "
            f"{b('post', 'draws'):.0f} draws (two subsamples), the 95% interval of the post-2008 slope is "
            f"{b('post', 'beta_chosen_p2.5'):.2f} to {b('post', 'beta_chosen_p97.5'):.2f}, and that of after minus before is "
            f"{b('post_minus_pre', 'beta_common_p2.5'):.2f} to {b('post_minus_pre', 'beta_common_p97.5'):.2f} at one common lambda and "
            f"{b('post_minus_pre', 'beta_chosen_p2.5'):.2f} to {b('post_minus_pre', 'beta_chosen_p97.5'):.2f} with each period's own "
            "(`output/tables/bootstrap.md`)."]
    (TABLES / "age_profiles.md").write_text("\n".join(out) + "\n")
    print("\n".join(out))


if __name__ == "__main__":
    args = sys.argv[1:]
    mode = args[0] if args else ""
    if mode == "search":
        if set(args[1:]) - set(tp.PROFILES):
            sys.exit(__doc__)
        run_search(args[1:])
    elif mode == "replicates":
        jobs = int(args[args.index("--jobs") + 1]) if "--jobs" in args else 1
        budget = float(args[args.index("--budget") + 1]) if "--budget" in args else None
        run_replicates(replicate_specs(load_profile("main")), jobs, budget)
    else:
        {"python": run_python, "compare": run_compare, "table": run_table}.get(mode, lambda: sys.exit(__doc__))()
