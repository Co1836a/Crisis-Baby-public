"""Descriptive exhibits, Python part: thesis Table 1 on the corrected data and the series behind Figures 1, 2, 7.

    python code/02_analysis/21_summary.py python    computed in Python -> output/tables/summary_python.csv
    python code/02_analysis/21_summary.py compare   Stata's output/tables/summary.csv (21_summary.do) against
                                                    the Python numbers; fails if they differ
    python code/02_analysis/21_summary.py table     output/tables/summary.md, from the Stata numbers

No regression. Every statistic is computed on each implicate with the SCF weights and averaged over the five
implicates. The experienced return is taken at the lambda the pooled participation probit chooses.

    stats    mean, standard deviation and 10th, 50th and 90th percentiles (Stata's summarize with aweights and
             _pctile) for all households and for stock-market participants; indicators have a mean only
    wave     by survey wave: the three participation rates, the mean experienced return, and both for old
             heads (older than old_above), young heads (young_upto or younger) and their difference
    corr     across waves, the correlation of the old-minus-young difference in experienced returns with that
             in participation: all waves, and the waves before and after 2008
    returns  the real stock return of calendar year crisis_year
    lambda   the lambda of the experienced return above

Income and liquid assets are winsorised at the 1st and 99th percentiles within wave by the build
(02_clean_scf.do); dollars are those of the extract (extract_vintage).
"""
import sys
from pathlib import Path

import numpy as np
import pandas as pd

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "code" / "lib"))

from analysis_data import load_analysis          # noqa: E402
from compare import compare_tables               # noqa: E402
from config import load_profile                  # noqa: E402
from estimate import IMPLICATES                  # noqa: E402
from experience import lambda_index              # noqa: E402
from lambda_rule import chosen_lambda            # noqa: E402

TABLES = ROOT / "output" / "tables"
KEYS = ["table", "sample", "variable", "stat"]
COLUMNS = KEYS + ["value", "n"]
INDICATORS = ["stock_participation", "taxable_participation", "retirement_participation"]
VARIABLES = ["age", "real_liq", "real_fin", "real_income", "risktol", "experience", "risky_share"] + INDICATORS
PERCENTILES = (10, 50, 90)
EXTRA = ["real_liq", "real_fin", "real_income", "risky_share", "risk_tolerance", "taxable_participation",
         "retirement_participation", "wgt_norm"]


def load(cfg):
    """Household rows with the experienced return at the pooled lambda (column `experience`) and risk
    tolerance on the scale of the regressions (`risktol`). Returns (frame, lambda)."""
    search = __import__("10_lambda_search")
    lam = chosen_lambda(cfg, "participation", "pooled")
    column = f"A_{lambda_index(lam, cfg)}"
    df = load_analysis([column], cfg["educ_coding"], cfg["derived"], extra=EXTRA)
    df = df.rename(columns={column: "experience"})
    df["risktol"] = search.risk_tolerance_scale(df.risk_tolerance, cfg)
    return df, lam


def weighted_stats(x, w):
    """Mean and standard deviation as Stata's summarize with aweights, and the weighted percentiles of
    _pctile; missing values are left out, as in Stata."""
    strength = __import__("20_strength")
    x, w = np.asarray(x, float), np.asarray(w, float)
    keep = ~np.isnan(x)
    x, w = x[keep], w[keep]
    mean = float(w @ x) / w.sum()
    sd = np.sqrt(float(w @ (x - mean) ** 2) / w.sum() * len(x) / (len(x) - 1))
    out = {"mean": mean, "sd": sd}
    out.update({f"p{p}": strength.weighted_percentile(x, w, p) for p in PERCENTILES})
    return out


def over_implicates(df, func):
    """Mean over the five implicates of a statistic (or a dict of statistics) computed on each."""
    parts = [func(df[df.implicate == m]) for m in IMPLICATES]
    if isinstance(parts[0], dict):
        return {k: float(np.mean([p[k] for p in parts])) for k in parts[0]}
    return float(np.mean(parts))


def wmean(d, v):
    return float(np.average(d[v], weights=d.wgt_norm))


def run_python():
    cfg = load_profile("main")
    df, lam = load(cfg)
    out = [{"table": "lambda", "sample": "pooled", "variable": "experience", "stat": "lambda", "value": lam}]

    def add(table, sample, variable, stat, value, n=np.nan):
        out.append({"table": table, "sample": str(sample), "variable": variable, "stat": stat, "value": value, "n": n})

    for sample, d in (("all", df), ("participants", df[df.stock_participation == 1])):
        n = int((d.implicate == 1).sum())
        for v in VARIABLES:
            stats = over_implicates(d, lambda part: weighted_stats(part[v], part.wgt_norm))
            for stat, value in stats.items():
                if stat == "mean" or v not in INDICATORS:
                    add("stats", sample, v, stat, value, n)

    gaps = []
    for year in cfg["waves"]:
        d = df[df.year == year]
        n = int((d.implicate == 1).sum())
        for v in INDICATORS + ["experience"]:
            add("wave", year, v, "mean", over_implicates(d, lambda part: wmean(part, v)), n)
        gap = {}
        for v in ("experience", "stock_participation"):
            old = over_implicates(d[d.age > cfg["old_above"]], lambda part: wmean(part, v))
            young = over_implicates(d[d.age <= cfg["young_upto"]], lambda part: wmean(part, v))
            add("wave", year, v, "mean_old", old, n)
            add("wave", year, v, "mean_young", young, n)
            add("wave", year, v, "old_minus_young", old - young, n)
            gap[v] = old - young
        gaps.append((year, gap["experience"], gap["stock_participation"]))

    gaps = np.array(gaps)
    post = gaps[:, 0] >= cfg["post_start"]
    for sample, rows in (("pooled", gaps[:, 0] > 0), ("pre", ~post), ("post", post)):
        add("corr", sample, "old_minus_young", "corr", float(np.corrcoef(gaps[rows, 1], gaps[rows, 2])[0, 1]),
            int(rows.sum()))

    r = pd.read_stata(cfg["derived"] / "returns_annual.dta")
    # the row labelled y holds the return from January of y-1 to January of y: calendar year y-1 (01_returns.do)
    crisis = r.loc[r.year == cfg["crisis_year"] + 1, "real_return"]
    assert len(crisis) == 1
    add("returns", cfg["crisis_year"], "real_return", "value", float(crisis.iloc[0]))

    res = pd.DataFrame(out, columns=COLUMNS)
    res.to_csv(TABLES / "summary_python.csv", index=False, float_format="%.10g")
    print(res.to_string(index=False, float_format=lambda x: f"{x:.4f}"))


def run_compare():
    compare_tables(TABLES / "summary.csv", TABLES / "summary_python.csv", KEYS, relative=("value",), rel_tol=1e-6)


def run_table():
    cfg = load_profile("main")
    t = pd.read_csv(TABLES / "summary.csv", dtype={"sample": str}).set_index(KEYS)
    value = lambda *key: t.loc[key, "value"]          # noqa: E731
    lam = value("lambda", "pooled", "experience", "lambda")
    label = {"age": "Age", "real_liq": "Liquid assets ($)", "real_fin": "Financial assets ($)",
             "real_income": "Income ($)", "risktol": "Risk tolerance (1-4)", "risky_share": "Risky share",
             "experience": f"Experienced return (lambda {lam:.1f})",
             "stock_participation": "Holds stocks", "taxable_participation": "Taxable account",
             "retirement_participation": "Retirement account"}
    digits = {"age": 1, "real_liq": 0, "real_fin": 0, "real_income": 0, "risktol": 2, "risky_share": 3, "experience": 4}
    out = ["<!-- Written by code/02_analysis/21_summary.py from output/tables/summary.csv (Stata). Do not edit by hand. -->", "",
           f"Summary statistics, SCF {cfg['waves'][0]}-{cfg['waves'][-1]}, heads aged {cfg['age_min']} to "
           f"{cfg['age_max']} with positive liquid assets. SCF weights; each statistic is the mean over the five "
           f"implicates. Dollars of the extract ({cfg['extract_vintage']}); income and liquid assets are winsorised at "
           "the 1st and 99th percentiles within wave."]
    for sample, title, rows in (("all", "All households", VARIABLES),
                                ("participants", "Stock-market participants", VARIABLES[:7])):
        n = t.loc[("stats", sample, "age", "mean"), "n"]
        out += ["", f"**{title}** (N = {n:,.0f} on implicate 1)", "", "| | Mean | SD | p10 | p50 | p90 |",
                "| --- | --- | --- | --- | --- | --- |"]
        for v in rows:
            if v in INDICATORS:
                out.append(f"| {label[v]} | {value('stats', sample, v, 'mean'):.3f} | | | | |")
            else:
                cells = [f"{value('stats', sample, v, s):,.{digits[v]}f}" for s in ("mean", "sd", "p10", "p50", "p90")]
                out.append(f"| {label[v]} | " + " | ".join(cells) + " |")
    old, young = cfg["old_above"], cfg["young_upto"]
    out += ["", f"**By wave.** Old: heads older than {old}; young: {young} or younger.", "",
            "| Wave | Holds stocks | Taxable | Retirement | Mean experienced return | Old minus young: experienced return | Old minus young: participation |",
            "| --- | --- | --- | --- | --- | --- | --- |"]
    for year in cfg["waves"]:
        y = str(year)
        out.append(f"| {y} | " + " | ".join(f"{100 * value('wave', y, v, 'mean'):.1f}%" for v in INDICATORS)
                   + f" | {value('wave', y, 'experience', 'mean'):.4f} | {value('wave', y, 'experience', 'old_minus_young'):.4f}"
                   + f" | {value('wave', y, 'stock_participation', 'old_minus_young'):.3f} |")
    out += ["", "Correlation of the two old-minus-young differences across waves: "
            + ", ".join(f"{value('corr', s, 'old_minus_young', 'corr'):.3f} ({name})"
                        for s, name in (("pooled", "all waves"), ("pre", "before 2008"), ("post", "after 2008"))) + ".",
            "", f"Real stock return of {cfg['crisis_year']}: "
            f"{100 * value('returns', str(cfg['crisis_year']), 'real_return', 'value'):.1f}%."]
    (TABLES / "summary.md").write_text("\n".join(out) + "\n")
    print("\n".join(out))


if __name__ == "__main__":
    mode = sys.argv[1] if len(sys.argv) == 2 else ""
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    if mode == "python":
        run_python()
    elif mode == "compare":
        run_compare()
    elif mode == "table":
        run_table()
    else:
        sys.exit("usage: python code/02_analysis/21_summary.py python | compare | table")
