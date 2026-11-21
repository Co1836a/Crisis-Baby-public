"""Bridge table, Python part (decision 37): the lambda each step would choose, and the table itself.

The Stata part (02_bridge.do) rebuilds the data under each bridge step and re-estimates the thesis
regressions at the thesis lambdas. This script adds what needs a grid search, and writes the table.

    python code/02_analysis/03_bridge_table.py lambda <step> [<step> ...]
        For each step: the profile log-likelihood of the participation probit on the lambda grid of
        config/config.do, for the pooled, pre-2008 and post-2008 samples and each implicate (about one
        minute per step). Two rules for the best lambda are recorded:
          imp1   the thesis rule: the grid point with the highest log-likelihood on implicate 1
          sum5   the Step 1.3 rule: the highest log-likelihood summed over the five implicates
        with the Rubin coefficient and robust standard error at each. Weights are divided by one
        constant (their mean on the pooled sample, implicate 1), the same in every subsample.
        Out: data/derived/profiles/<step>/bridge_lambda.csv, bridge_profile_loglik.csv

    python code/02_analysis/03_bridge_table.py table
        Out: output/tables/bridge_table.csv    every number, long format
             output/tables/bridge_lambda.csv   best lambda by step, sample and rule
             output/tables/bridge_table.md     the table as it is quoted in docs/bridge_table.md
        Also checks the first row against the thesis (config/thesis_targets.csv, three decimals) and the
        Python coefficients at the thesis lambdas against Stata's.

Run from the project root.
"""
import sys
from pathlib import Path

import numpy as np
import pandas as pd

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "code" / "lib"))

from analysis_data import load_analysis, thesis_design     # noqa: E402
from config import load_config, load_profile                # noqa: E402
from experience import lambda_grid, lambda_index            # noqa: E402
from lambda_grid import profile_lambda                      # noqa: E402
from probit import fit_probit                               # noqa: E402
from rubin import rubin_scalar                              # noqa: E402

TABLES = ROOT / "output" / "tables"
SAMPLES = ["pooled", "pre", "post"]
STEP_LABELS = {
    "thesis": "Thesis settings, rebuilt from raw data",
    "educ": "Education from EDCL (was EDUC = 12, 13, 14)",
    "deflation": "Extract dollars used as they are (were deflated a second time)",
    "risk": "Risk tolerance reversed, so that higher = more tolerant",
    "reteq": "Retirement equity from RETEQ, taxable from STOCKS + STMUTF (was a residual)",
    "timing": "Return histories end with the calendar year before the survey (ended a year earlier)",
    "vintage": "2025-dollar extracts (were 2022-dollar)",
}


def sample_mask(df, sample, cfg):
    post = df.year >= cfg["post_start"]
    return {"pooled": df.year > 0, "pre": ~post, "post": post}[sample]


def lambda_search(cfg, derived=None):
    """Profile log-likelihoods and best lambdas for one profile. Returns (choices, profiles) DataFrames."""
    derived = cfg["derived"] if derived is None else derived
    grid = lambda_grid(cfg)
    a_cols = [f"A_{j}" for j in range(len(grid))]
    df = load_analysis(a_cols, cfg["educ_coding"], derived=derived)
    pooled1 = df.implicate == 1
    scale = df.wgt[pooled1].mean()                       # one constant for every sample and implicate
    thesis_lambda = {s: cfg[f"thesis_lambda_{s}"] for s in SAMPLES}
    choices, profiles = [], []
    for sample in SAMPLES:
        mask = sample_mask(df, sample, cfg)
        loglik = np.empty((5, len(grid)))
        fits = []
        for m in range(1, 6):
            d = df[(df.implicate == m) & mask]
            Xb, _, rows = thesis_design(d)
            assert rows.all()
            y, w = d.stock_participation.to_numpy(float), d.wgt.to_numpy(float) / scale
            A = d[a_cols].to_numpy(float)
            prof = profile_lambda(y, Xb, A, w)
            loglik[m - 1] = prof.loglik
            fits.append((y, Xb, A, w, prof.coef))
        picks = {"thesis": lambda_index(thesis_lambda[sample], cfg),
                 "imp1": int(np.argmax(loglik[0])),
                 "sum5": int(np.argmax(loglik.sum(axis=0)))}
        for rule, j in picks.items():
            b, v = [], []
            for y, Xb, A, w, coef in fits:
                X = np.column_stack([A[:, j], Xb])
                res = fit_probit(y, X, w, start=coef[j], robust=True)
                b.append(res.coef[0])
                v.append(res.cov[0, 0])
            comb = rubin_scalar(b, v)
            choices.append({"profile": cfg["profile"], "sample": sample, "rule": rule, "lambda": round(float(grid[j]), 10),
                            "b": comb.b, "se": comb.se, "at_grid_edge": bool(j in (0, len(grid) - 1)),
                            "loglik_imp1": loglik[0, j], "loglik_sum5": loglik[:, j].sum()})
        for j, lam in enumerate(grid):
            profiles.append({"profile": cfg["profile"], "sample": sample, "lambda": round(float(lam), 10),
                             "loglik_imp1": loglik[0, j], "loglik_sum5": loglik[:, j].sum()})
    return pd.DataFrame(choices), pd.DataFrame(profiles)


def run_lambda(steps):
    for step in steps:
        cfg = load_profile(step)
        choices, profiles = lambda_search(cfg)
        choices.to_csv(cfg["derived"] / "bridge_lambda.csv", index=False)
        profiles.to_csv(cfg["derived"] / "bridge_profile_loglik.csv", index=False)
        print(choices.to_string(index=False, float_format=lambda x: f"{x:.4f}"))


def cell(b, se, digits=3):
    return "" if pd.isna(b) else (f"{b:.{digits}f}" if pd.isna(se) else f"{b:.{digits}f} ({se:.{digits}f})")


def run_table():
    cfg = load_config()
    steps = str(cfg["bridge_steps"]).split()
    stata = pd.read_csv(TABLES / "bridge_stata.csv")
    targets = pd.read_csv(ROOT / "config" / "thesis_targets.csv")
    lam = pd.concat([pd.read_csv(ROOT / "data" / "derived" / "profiles" / s / "bridge_lambda.csv")
                     for s in steps if (ROOT / "data" / "derived" / "profiles" / s / "bridge_lambda.csv").exists()],
                    ignore_index=True)
    done = [s for s in steps if s in set(stata.profile)]

    # --- checks
    est = stata[stata.se.notna()]
    thesis = est[est.profile == "thesis"].merge(targets, on=["outcome", "sample"], suffixes=("", "_thesis"))
    thesis["match"] = ((thesis.b - thesis.b_thesis).abs() < 0.0005) & ((thesis.se - thesis.se_thesis).abs() < 0.0005)
    print("Row 'thesis' against the thesis as printed (three decimals):")
    print(thesis[["outcome", "sample", "lambda", "b", "se", "b_thesis", "se_thesis", "match"]]
          .to_string(index=False, float_format=lambda x: f"{x:.4f}"))
    print("ALL MATCH" if thesis.match.all() and len(thesis) == targets.se.notna().sum() else "MISMATCH")
    both = est[est.outcome == "participation"].merge(lam[lam.rule == "thesis"], on=["profile", "sample"],
                                                     suffixes=("_stata", "_python"))
    gap = max((both.b_stata - both.b_python).abs().max(), (both.se_stata - both.se_python).abs().max())
    print(f"Participation at the thesis lambdas, Stata against Python, all steps: largest difference {gap:.2e}")

    # --- long file
    long = stata.copy()
    long["rule"] = "thesis"
    extra = lam[lam.rule != "thesis"].assign(outcome="participation", step=lambda d: d.profile.map({s: i + 1 for i, s in enumerate(steps)}))
    long = pd.concat([long, extra[["step", "profile", "outcome", "sample", "rule", "lambda", "b", "se"]]], ignore_index=True)
    long.sort_values(["step", "outcome", "sample", "rule"]).to_csv(TABLES / "bridge_table.csv", index=False)
    lam.to_csv(TABLES / "bridge_lambda.csv", index=False)

    # --- markdown
    def get(profile, outcome, sample):
        r = stata[(stata.profile == profile) & (stata.outcome == outcome) & (stata["sample"] == str(sample))]
        return (r.b.iloc[0], r.se.iloc[0]) if len(r) else (np.nan, np.nan)

    def target(outcome, sample):
        r = targets[(targets.outcome == outcome) & (targets["sample"] == sample)]
        return (r.b.iloc[0], r.se.iloc[0]) if len(r) else (np.nan, np.nan)

    tl = {k: cfg[f"thesis_lambda_{k}"] for k in ("pooled", "pre", "post", "share", "risk", "account")}
    out = ["<!-- Written by code/02_analysis/03_bridge_table.py. Do not edit by hand. -->", ""]
    out += ["**Steps.** Each row changes one thing in the row above it and keeps everything else.", "",
            "| Step | Change |", "| --- | --- |"]
    out += [f"| {i} {s} | {STEP_LABELS[s]} |" for i, s in enumerate(done)]

    out += ["", f"**A. Participation probit: coefficient on the experienced return (standard error), at the thesis lambdas.**", "",
            f"| Step | Pooled, lambda {tl['pooled']} | Pre-2008, lambda {tl['pre']} | Post-2008, lambda {tl['post']} |",
            "| --- | --- | --- | --- |",
            "| Thesis, as printed | " + " | ".join(cell(*target("participation", s)) for s in SAMPLES) + " |"]
    out += [f"| {i} {s} | " + " | ".join(cell(*get(s, "participation", k)) for k in SAMPLES) + " |" for i, s in enumerate(done)]

    out += ["", "**B. Participation probit: the lambda each step would choose, and the coefficient there.** "
            "First number: best lambda on implicate 1 (the thesis rule). Second: best lambda on the log-likelihood "
            "summed over five implicates (the Step 1.3 rule), with the coefficient at that lambda. "
            f"Grid {cfg['lambda_min']} to {cfg['lambda_min'] + cfg['lambda_step'] * (cfg['lambda_n'] - 1):g}; "
            "a star marks a lambda at the edge of the grid.", "",
            "| Step | Pooled: lambda | Pooled: coefficient | Pre-2008: lambda | Pre-2008: coefficient | Post-2008: lambda | Post-2008: coefficient |",
            "| --- | --- | --- | --- | --- | --- | --- |"]
    for i, s in enumerate(done):
        cells = []
        for k in SAMPLES:
            r = lam[(lam.profile == s) & (lam["sample"] == k)].set_index("rule")
            if len(r) == 0:
                cells += ["", ""]
                continue
            star = lambda rule: "*" if r.loc[rule, "at_grid_edge"] else ""
            cells += [f"{r.loc['imp1', 'lambda']:.1f}{star('imp1')} / {r.loc['sum5', 'lambda']:.1f}{star('sum5')}",
                      cell(r.loc["sum5", "b"], r.loc["sum5", "se"])]
        out.append(f"| {i} {s} | " + " | ".join(cells) + " |")

    out += ["", f"**C. Other thesis regressions.** Risky share among participants (OLS, lambda {tl['share']}); risk tolerance "
            f"(ordered probit, lambda {tl['risk']}); taxable and retirement participation (probit, lambda {tl['account']}).", "",
            "| Step | Risky share | Risk tolerance | Taxable, pooled | Taxable, pre | Taxable, post | Retirement, pooled | Retirement, pre | Retirement, post |",
            "| --- | --- | --- | --- | --- | --- | --- | --- | --- |"]
    keys = [("risky_share", "pooled"), ("risk_tolerance", "pooled")] + [(a, k) for a in ("taxable", "retirement") for k in SAMPLES]
    out.append("| Thesis, as printed | " + " | ".join(cell(*target(o, k)) for o, k in keys) + " |")
    out += [f"| {i} {s} | " + " | ".join(cell(*get(s, o, k)) for o, k in keys) + " |" for i, s in enumerate(done)]

    waves = cfg["waves"]
    show = [waves[0], [w for w in waves if w < cfg["post_start"]][-1], waves[-1]]
    out += ["", "**D. Descriptive rows** (implicate 1, weighted). The last columns give the share of \"retirement participants\" "
            "who hold no retirement equity by the Fed's RETEQ.", "",
            "| Step | Holds stocks | Taxable | Retirement | Mean income ($) | " + " | ".join(f"No RETEQ, {w}" for w in show) + " |",
            "| --- | --- | --- | --- | --- | " + " | ".join("---" for _ in show) + " |",
            "| Thesis, as printed (Table 1) | " + " | ".join(
                [cell(target(f"mean_{v}_participation", "pooled")[0], np.nan) for v in ("stock", "taxable", "retirement")]
                + [f"{target('mean_real_income', 'pooled')[0]:,.0f}"] + ["" for _ in show]) + " |"]
    for i, s in enumerate(done):
        row = [cell(get(s, f"mean_{v}_participation", "pooled")[0], np.nan) for v in ("stock", "taxable", "retirement")]
        row += [f"{get(s, 'mean_real_income', 'pooled')[0]:,.0f}"]
        row += [f"{100 * get(s, 'ret_part_without_reteq', w)[0]:.1f}%" for w in show]
        out.append(f"| {i} {s} | " + " | ".join(row) + " |")
    (TABLES / "bridge_table.md").write_text("\n".join(out) + "\n")
    print(f"Wrote {TABLES / 'bridge_table.md'} ({len(done)} of {len(steps)} steps)")


if __name__ == "__main__":
    if len(sys.argv) >= 3 and sys.argv[1] == "lambda":
        run_lambda(sys.argv[2:])
    elif len(sys.argv) == 2 and sys.argv[1] == "table":
        run_table()
    else:
        sys.exit(__doc__)
