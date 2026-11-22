"""Step 1.3, Python part: one rule for lambda, on the grid from -1 to 5.

    python code/02_analysis/13_lambda_rule.py python    computed in Python -> output/tables/lambda_rule_python.csv
    python code/02_analysis/13_lambda_rule.py compare   Stata's output/tables/lambda_rule.csv (13_lambda_rule.do)
                                                        against the Python numbers; fails if they differ
    python code/02_analysis/13_lambda_rule.py table     output/tables/lambda_rule.md, from the Stata numbers
                                                        and the grid search (lambda_profile.csv)

The rule: for each outcome and sample, the grid point with the highest log-likelihood summed over the five
implicates (10_lambda_search.py). This script estimates each probit at the chosen lambda, at its two
neighbours on the grid and at the thesis lambda, as 13_lambda_rule.do does. The table adds, from the grid
search, how well the data pin lambda down: the grid points whose log-likelihood, as the mean over the five
implicates (the scale of one dataset), is within 1.92 of the best, and every local peak.
"""
import sys
from pathlib import Path

import numpy as np
import pandas as pd

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "code" / "lib"))

from compare import compare_tables                                              # noqa: E402
from config import load_profile                                                 # noqa: E402
from estimate import SAMPLES, combine_coefficients, fit_implicates, sample_mask  # noqa: E402
from experience import lambda_index                                             # noqa: E402
from lambda_rule import chosen_lambda                                           # noqa: E402

TABLES = ROOT / "output" / "tables"
OUTCOMES = {"participation": "stock_participation", "taxable": "taxable_participation",
            "retirement": "retirement_participation"}
KEYS = ["outcome", "sample", "item"]
COLUMNS = KEYS + ["lambda", "b", "se", "ll_imp1", "ll_mean5", "n_imp1"]
CUTOFF = 1.92          # half the 95% point of a chi-squared with one degree of freedom (plan Step 2.6)


def run_python():
    search = __import__("10_lambda_search")
    cfg = load_profile("main")
    df, grids, cols = search.load_with_experience(cfg, python_experience=True, outcomes=list(OUTCOMES.values()))
    out = []
    for outcome, column in OUTCOMES.items():
        for sample in SAMPLES:
            mask = sample_mask(df, sample, cfg)
            lam = chosen_lambda(cfg, outcome, sample)
            thesis = cfg[f"thesis_lambda_{sample if outcome == 'participation' else 'account'}"]
            points = [("chosen", lam), ("below", round(lam - cfg["lambda_step"], 6)),
                      ("above", round(lam + cfg["lambda_step"], 6)), ("thesis", thesis)]
            best = None
            for item, value in points:
                try:
                    j = lambda_index(value, cfg)
                except ValueError:
                    continue                                   # a neighbour beyond the edge of the grid
                fits = fit_implicates(df, mask, [cols["power"][j]], pension=cfg["pension_control"], outcome=column)
                c = combine_coefficients(fits, ["experience"])["experience"]
                ll = np.array([f.loglik for f in fits])
                best = ll.mean() if item == "chosen" else best
                assert item == "thesis" or ll.mean() <= best + 1e-6, f"{outcome}, {sample}: {value} beats {lam}"
                out.append({"outcome": outcome, "sample": sample, "item": item, "lambda": value, "b": c.b, "se": c.se,
                            "ll_imp1": ll[0], "ll_mean5": ll.mean(), "n_imp1": fits[0].n})
        print(f"{outcome}: done", flush=True)
    res = pd.DataFrame(out, columns=COLUMNS)
    res.to_csv(TABLES / "lambda_rule_python.csv", index=False, float_format="%.10g")
    print(res.to_string(index=False, float_format=lambda x: f"{x:.4f}"))


def run_compare():
    compare_tables(TABLES / "lambda_rule.csv", TABLES / "lambda_rule_python.csv", KEYS)


def intervals(lam, inside):
    """Runs of consecutive grid points that are inside, as text: '0.7 to 1.2; 2.0'."""
    runs, start = [], None
    for i, ok in enumerate(list(inside) + [False]):
        if ok and start is None:
            start = i
        if not ok and start is not None:
            runs.append(f"{lam[start]:.1f}" if i - 1 == start else f"{lam[start]:.1f} to {lam[i - 1]:.1f}")
            start = None
    return "; ".join(runs)


def run_table():
    cfg = load_profile("main")
    t = pd.read_csv(TABLES / "lambda_rule.csv").set_index(KEYS)
    prof = pd.read_csv(TABLES / "lambda_profile.csv")
    prof = prof[prof.form == "power"]
    label = {"pooled": "Pooled", "pre": "Before 2008", "post": "After 2008"}
    lo, hi = cfg["lambda_min"], cfg["lambda_min"] + cfg["lambda_step"] * (cfg["lambda_n"] - 1)
    est = lambda r: f"{r.b:.3f} ({r.se:.3f})"
    out = ["<!-- Written by code/02_analysis/13_lambda_rule.py from output/tables/lambda_rule.csv (Stata) and lambda_profile.csv. Do not edit by hand. -->", "",
           f"Rule: for each outcome and sample, the lambda on the grid {lo:g} to {hi:g} (step {cfg['lambda_step']:g}) with the highest "
           "log-likelihood summed over the five implicates. Probit coefficients on the experienced return, five implicates, "
           "Rubin's rules, robust standard errors. \"Within 1.92\": grid points whose log-likelihood, as the mean over the "
           "five implicates with weights averaging one, is within 1.92 of the best; a rough 95% set, not a test. "
           "\"Other peaks\": every other local maximum on the grid, with its gap to the best in the same units "
           "(a peak at the first or last grid point means the log-likelihood is still rising there).", "",
           "| Outcome | Sample | Thesis lambda | Coefficient there | Chosen lambda | Coefficient there | Within 1.92 | Other peaks (gap) |",
           "| --- | --- | --- | --- | --- | --- | --- | --- |"]
    for outcome in OUTCOMES:
        for s in SAMPLES:
            q = prof[(prof.outcome == outcome) & (prof["sample"] == s)].sort_values("param")
            lam, m = q.param.to_numpy(), q.ll_sum5.to_numpy() / 5
            j = int(np.argmax(m))
            c, th = t.loc[(outcome, s, "chosen")], t.loc[(outcome, s, "thesis")]
            assert abs(lam[j] - c["lambda"]) < 1e-9, "lambda_rule.csv and lambda_profile.csv disagree: rerun both"
            peaks = [f"{lam[i]:.1f} ({m[i] - m[j]:.2f})" for i in range(len(m)) if i != j
                     and (i == 0 or m[i] > m[i - 1]) and (i == len(m) - 1 or m[i] > m[i + 1])]
            out.append(f"| {outcome.capitalize()} | {label[s]} | {th['lambda']:.1f} | {est(th)} | {c['lambda']:.1f} | {est(c)} | "
                       f"{intervals(lam, m >= m[j] - CUTOFF)} | {'; '.join(peaks) if peaks else 'none'} |")
    (TABLES / "lambda_rule.md").write_text("\n".join(out) + "\n")
    print("\n".join(out))


if __name__ == "__main__":
    mode = sys.argv[1] if len(sys.argv) == 2 else ""
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    {"python": run_python, "compare": run_compare, "table": run_table}.get(mode, lambda: sys.exit(__doc__))()
