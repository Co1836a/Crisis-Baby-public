"""Step 1.5, Python part: plan eligibility replaces the holding of an account plan as the pension control.

    python code/02_analysis/14_pension_control.py python    computed in Python -> output/tables/pension_control_python.csv
    python code/02_analysis/14_pension_control.py compare   Stata's output/tables/pension_control.csv
                                                            (14_pension_control.do) against the Python numbers
    python code/02_analysis/14_pension_control.py table     output/tables/pension_control.md, from the Stata numbers

The participation probit under each value of the pension_control switch (config/config.do): thesis (holds an
account-type plan), eligibility (in a plan on the current job or eligible for one; the main specification),
offered (the employer offers a plan) and none. Defined-benefit coverage is a control in every row. Each
specification is estimated twice in each sample: at the lambda that the main specification chooses, so that
only the control differs between rows, and at the lambda that the specification itself chooses
(10_lambda_search.py, searches part_<name>). The file also holds the share of households with each pension
variable, by wave.
"""
import sys
from pathlib import Path

import numpy as np
import pandas as pd

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "code" / "lib"))

from analysis_data import PENSION_CONTROLS                                      # noqa: E402
from compare import compare_tables                                              # noqa: E402
from config import load_profile                                                 # noqa: E402
from estimate import SAMPLES, combine_coefficients, fit_implicates, sample_mask  # noqa: E402
from experience import lambda_index                                             # noqa: E402
from lambda_rule import chosen_lambda                                           # noqa: E402

TABLES = ROOT / "output" / "tables"
KEYS = ["table", "spec", "sample", "item"]
COLUMNS = KEYS + ["lambda", "b", "se", "b_control", "se_control", "ll_mean5", "n"]
# The control that each specification adds to defined-benefit coverage (none adds nothing)
CONTROL = {name: (cols[1] if len(cols) > 1 else None) for name, cols in PENSION_CONTROLS.items()}
SHARES = ["has_db_pension", "has_dc_pension", "plan_eligible", "plan_offered"]
LABEL = {"thesis": "Holds an account plan (thesis)", "eligibility": "In a plan or eligible (main)",
         "offered": "Employer offers a plan", "none": "No account-plan control"}


def own_lambda(cfg, spec, sample):
    outcome = "participation" if spec == cfg["pension_control"] else f"part_{spec}"
    return chosen_lambda(cfg, outcome, sample)


def run_python():
    search = __import__("10_lambda_search")
    cfg = load_profile("main")
    df, grids, cols = search.load_with_experience(cfg, python_experience=True,
                                                  outcomes=["stock_participation", "has_dc_pension", "has_db_pension"])
    out = []
    for spec, control in CONTROL.items():
        for sample in SAMPLES:
            mask = sample_mask(df, sample, cfg)
            for item, lam in (("main_lambda", chosen_lambda(cfg, "participation", sample)),
                              ("own_lambda", own_lambda(cfg, spec, sample))):
                regressors = [cols["power"][lambda_index(lam, cfg)]] + ([control] if control else [])
                fits = fit_implicates(df, mask, regressors, pension="none")
                c = combine_coefficients(fits, ["experience", "control"][:len(regressors)])
                x = c.get("control")
                out.append({"table": "coef", "spec": spec, "sample": sample, "item": item, "lambda": lam,
                            "b": c["experience"].b, "se": c["experience"].se,
                            "b_control": x.b if x else np.nan, "se_control": x.se if x else np.nan,
                            "ll_mean5": np.mean([f.loglik for f in fits]), "n": fits[0].n})
        print(f"{spec}: done", flush=True)
    for v in SHARES:
        for year, d in df.groupby("year"):
            out.append({"table": "share", "spec": v, "sample": str(year), "item": "mean",
                        "b": np.average(d[v], weights=d.wgt), "n": len(d)})
    res = pd.DataFrame(out, columns=COLUMNS)
    res.to_csv(TABLES / "pension_control_python.csv", index=False, float_format="%.10g")
    print(res.to_string(index=False, float_format=lambda x: f"{x:.4f}"))


def run_compare():
    compare_tables(TABLES / "pension_control.csv", TABLES / "pension_control_python.csv", KEYS)


def run_table():
    cfg = load_profile("main")
    t = pd.read_csv(TABLES / "pension_control.csv", dtype={"sample": str})
    coef, share = t[t.table == "coef"].set_index(KEYS[1:]), t[t.table == "share"]
    label = {"pooled": "Pooled", "pre": "Before 2008", "post": "After 2008"}
    est = lambda b, se: "" if np.isnan(b) else f"{b:.3f} ({se:.3f})"
    out = ["<!-- Written by code/02_analysis/14_pension_control.py from output/tables/pension_control.csv (Stata). Do not edit by hand. -->", "",
           f"Participation probit under each pension control; the main specification is `{cfg['pension_control']}`. "
           "Defined-benefit coverage is a control in every row. Coefficient on the experienced return (standard error): "
           "five implicates, Rubin's rules, robust standard errors. \"Main lambda\": the lambda that the main "
           "specification chooses in that sample, so that only the control differs between rows. \"Own lambda\": "
           "the lambda that the row's own specification chooses. Log-likelihood: mean of five implicates, weights "
           "averaging one, at the own lambda.", "",
           "| Pension control | Sample | Main lambda | Coefficient there | Own lambda | Coefficient there | Coefficient on the control (own lambda) | Log-likelihood |",
           "| --- | --- | --- | --- | --- | --- | --- | --- |"]
    for spec in CONTROL:
        for s in SAMPLES:
            m, o = coef.loc[(spec, s, "main_lambda")], coef.loc[(spec, s, "own_lambda")]
            out.append(f"| {LABEL[spec]} | {label[s]} | {m['lambda']:.1f} | {est(m.b, m.se)} | {o['lambda']:.1f} | {est(o.b, o.se)} | "
                       f"{est(o.b_control, o.se_control)} | {o.ll_mean5:.1f} |")
    wide = share.pivot(index="sample", columns="spec", values="b")
    out += ["", "**Share of households with each pension variable, by wave** (sample of the regressions, SCF weights, five implicates).", "",
            "| Wave | Defined-benefit coverage | Holds an account plan | In a plan or eligible | Employer offers a plan |", "| --- | --- | --- | --- | --- |"]
    out += [f"| {y} | " + " | ".join(f"{100 * r[v]:.1f}%" for v in SHARES) + " |" for y, r in wide.iterrows()]
    (TABLES / "pension_control.md").write_text("\n".join(out) + "\n")
    print("\n".join(out))


if __name__ == "__main__":
    mode = sys.argv[1] if len(sys.argv) == 2 else ""
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    {"python": run_python, "compare": run_compare, "table": run_table}.get(mode, lambda: sys.exit(__doc__))()
