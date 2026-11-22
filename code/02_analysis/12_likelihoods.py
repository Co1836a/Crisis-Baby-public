"""Step 1.2, Python part: log-likelihoods on normalised weights (thesis Table 10 and the split LR statistic).

    python code/02_analysis/12_likelihoods.py python    computed in Python -> output/tables/likelihoods_python.csv
    python code/02_analysis/12_likelihoods.py compare   Stata's output/tables/likelihoods.csv (12_likelihoods.do)
                                                        against the Python numbers; fails if they differ
    python code/02_analysis/12_likelihoods.py table     output/tables/likelihoods.md, from the Stata numbers

Weights are the SCF weights divided by their mean on the pooled sample of implicate 1 (wgt_norm in the
build), the same numbers in every sample, so a log-likelihood is on the scale of one dataset of N
households and differences between models are in log points. The thesis used population-scale weights,
on which every log-likelihood and difference is about 4,300 times larger.

Three weighting forms for the experienced return (power, exponential, hyperbolic), each at its own best
parameter by the rule in force (code/02_analysis/10_lambda_search.py; under lambda_rule = thesis the
best parameter on implicate 1, which is how the thesis chose it). Log-likelihoods are reported for
implicate 1 and as the mean over the five implicates; the mean, not the sum, is on the scale of one dataset.
Split statistic: 2 x (best before 2008 + best after 2008 - best pooled), power form.
Rows: table = forms: sample, form, param, b, se (Rubin), ll_imp1, ll_mean5, n_imp1, k (parameters);
      table = split_lr: ll_imp1 and ll_mean5 hold the statistic, k the difference in parameters.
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
from lambda_rule import chosen_lambda                                           # noqa: E402

TABLES = ROOT / "output" / "tables"
FORMS = ["power", "exp", "hyp"]
KEYS = ["table", "sample", "form"]
COLUMNS = KEYS + ["param", "b", "se", "ll_imp1", "ll_mean5", "n_imp1", "k"]


def run_python():
    search = __import__("10_lambda_search")
    cfg = load_profile("main")
    df, grids, cols = search.load_with_experience(cfg, python_experience=True, outcomes=["stock_participation"])
    out, power = [], {}
    for sample in SAMPLES:
        mask = sample_mask(df, sample, cfg)
        for form in FORMS:
            par = chosen_lambda(cfg, "participation", sample, form, searched=True)
            j = int(np.argmin(np.abs(grids[form] - par)))
            assert abs(grids[form][j] - par) < 1e-9, f"{form} parameter {par} is not on its grid"
            fits = fit_implicates(df, mask, [cols[form][j]], pension=cfg["pension_control"])
            c = combine_coefficients(fits, ["experience"])["experience"]
            ll = np.array([f.loglik for f in fits])
            out.append({"table": "forms", "sample": sample, "form": form, "param": par, "b": c.b, "se": c.se,
                        "ll_imp1": ll[0], "ll_mean5": ll.mean(), "n_imp1": fits[0].n, "k": len(fits[0].all_coef)})
            if form == "power":
                power[sample] = (ll, len(fits[0].all_coef))
    lr = 2 * (power["pre"][0] + power["post"][0] - power["pooled"][0])
    out.append({"table": "split_lr", "sample": "all", "form": "power", "ll_imp1": lr[0], "ll_mean5": lr.mean(),
                "k": power["pre"][1] + power["post"][1] - power["pooled"][1]})
    res = pd.DataFrame(out, columns=COLUMNS)
    res.to_csv(TABLES / "likelihoods_python.csv", index=False, float_format="%.10g")
    print(res.to_string(index=False, float_format=lambda x: f"{x:.4f}"))


def run_compare():
    compare_tables(TABLES / "likelihoods.csv", TABLES / "likelihoods_python.csv", KEYS)


def run_table():
    cfg = load_profile("main")
    t = pd.read_csv(TABLES / "likelihoods.csv")
    choice = pd.read_csv(TABLES / "lambda_choice.csv")
    rule = "imp1" if cfg["lambda_rule"] == "thesis" else "sum5"
    edge = choice[choice.rule == rule].set_index(["form", "outcome", "sample"]).at_grid_edge
    label = {"pooled": "Pooled", "pre": "Before 2008", "post": "After 2008"}
    name = {"power": "Power (lambda)", "exp": "Exponential (rho)", "hyp": "Hyperbolic (h)"}
    which = "best on implicate 1" if rule == "imp1" else "best on the five implicates together"
    out = ["<!-- Written by code/02_analysis/12_likelihoods.py from output/tables/likelihoods.csv (Stata). Do not edit by hand. -->", "",
           f"Lambda rule: `{cfg['lambda_rule']}` (each form at the parameter that is {which}). Weights average one on the "
           "pooled sample, so log-likelihoods are on the scale of one dataset and gaps are in log points. "
           "\"Mean of five\" is the mean over the five implicates. A star marks a parameter at the edge of its grid.", "",
           "**Weighting forms (thesis Table 10).** Participation probit; gap = log-likelihood minus that of the best form in the same sample.", "",
           "| Sample | Form | Parameter | Coefficient (s.e.) | Log-likelihood, mean of five | Gap, mean of five | Gap, implicate 1 |",
           "| --- | --- | --- | --- | --- | --- | --- |"]
    forms = t[t.table == "forms"]
    for s in SAMPLES:
        g = forms[forms["sample"] == s].set_index("form")
        for f in sorted(FORMS, key=lambda f: -g.loc[f, "ll_mean5"]):
            r = g.loc[f]
            star = "*" if edge.get((f, "participation", s), 0) else ""
            digits = 3 if f == "exp" else 2 if f == "hyp" else 1
            out.append(f"| {label[s]} | {name[f]} | {r.param:.{digits}f}{star} | {r.b:.3f} ({r.se:.3f}) | {r.ll_mean5:,.2f} | "
                       f"{r.ll_mean5 - g.ll_mean5.max():.2f} | {r.ll_imp1 - g.ll_imp1.max():.2f} |")
    lr = t[t.table == "split_lr"].iloc[0]
    out += ["", f"**Split statistic.** 2 x (log-likelihood before 2008 + after 2008 - pooled), power form, each sample at its own "
            f"lambda: {lr.ll_mean5:.2f} as the mean of five implicates, {lr.ll_imp1:.2f} on implicate 1, for {lr.k:.0f} more "
            "parameters in the split model. Descriptive only: with survey weights and a searched lambda it has no chi-squared "
            "distribution, and Phase 2 replaces it with a test against simulated noise."]
    (TABLES / "likelihoods.md").write_text("\n".join(out) + "\n")
    print("\n".join(out))


if __name__ == "__main__":
    mode = sys.argv[1] if len(sys.argv) == 2 else ""
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    {"python": run_python, "compare": run_compare, "table": run_table}.get(mode, lambda: sys.exit(__doc__))()
