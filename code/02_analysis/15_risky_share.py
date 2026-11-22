"""Step 1.6, Python part: the risky share without overstating it, and risk tolerance for the appendix.

    python code/02_analysis/15_risky_share.py python    computed in Python -> output/tables/risky_share_python.csv
    python code/02_analysis/15_risky_share.py compare   Stata's output/tables/risky_share.csv (15_risky_share.do)
                                                        against the Python numbers; fails if they differ
    python code/02_analysis/15_risky_share.py table     output/tables/risky_share.md, from the Stata numbers

Pooled sample (thesis Table 2, columns 2 and 3). Three outcomes:
    risky_share     equity over financial assets among stock-market participants, least squares. Selected
                    sample: reported with its 95% interval, as a description.
    share_all       the same share for every household, zeros included, fractional probit (Papke and
                    Wooldridge 1996): no conditioning on participation, but the two margins are mixed.
                    Reported with its average marginal effect, which is in the units of the share.
    risk_tolerance  X3014 on the scale of config/config.do (corrected: higher = more tolerant), ordered probit.
Each at the lambda that its own search chooses (item chosen; 10_lambda_search.py) and at the thesis lambda
(item thesis), under the controls of the pension control in force (spec main) and, for the two thesis
regressions, under the thesis controls (spec thesis_controls: holding of an account plan and pct_liq_in_dc).
"""
import sys
from pathlib import Path

import numpy as np
import pandas as pd

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "code" / "lib"))

from compare import compare_tables                                    # noqa: E402
from config import load_profile                                       # noqa: E402
from estimate import fit_implicates, sample_mask                      # noqa: E402
from experience import lambda_index                                   # noqa: E402
from lambda_rule import chosen_lambda                                 # noqa: E402
from rubin import rubin_interval, rubin_scalar                        # noqa: E402

TABLES = ROOT / "output" / "tables"
KEYS = ["outcome", "spec", "item"]
COLUMNS = KEYS + ["lambda", "b", "se", "lo", "hi", "ame", "se_ame", "ll_mean5", "n_imp1"]
# outcome -> (column, model, participants only, thesis lambda in config, also under the thesis controls)
OUTCOMES = {"risky_share": ("risky_share", "ols", True, "share", True),
            "share_all": ("risky_share", "fracprobit", False, "share", False),
            "risk_tolerance": ("risktol", "oprobit", False, "risk", True)}


def run_python():
    search = __import__("10_lambda_search")
    cfg = load_profile("main")
    df, grids, cols = search.load_with_experience(cfg, python_experience=True,
                                                  outcomes=["risky_share", "risktol", "pct_liq_in_dc"])
    out = []
    for outcome, (column, model, participants, key, thesis_too) in OUTCOMES.items():
        mask = sample_mask(df, "pooled", cfg)
        if participants:
            mask = mask & (df.stock_participation == 1)
        points = [("chosen", chosen_lambda(cfg, outcome, "pooled")), ("thesis", cfg[f"thesis_lambda_{key}"])]
        specs = [("main", cfg["pension_control"], ())]
        if thesis_too:
            specs.append(("thesis_controls", "thesis", ("pct_liq_in_dc",)))
        for spec, pension, extra in specs:
            for item, lam in points:
                fits = fit_implicates(df, mask, [cols["power"][lambda_index(lam, cfg)]], pension=pension, outcome=column,
                                      model=model, extra=extra, ame=model == "fracprobit")
                c = rubin_scalar([f.coef[0] for f in fits], [f.cov[0, 0] for f in fits])
                lo, hi = rubin_interval(c)
                row = {"outcome": outcome, "spec": spec, "item": item, "lambda": lam, "b": c.b, "se": c.se, "lo": lo,
                       "hi": hi, "ll_mean5": np.mean([f.loglik for f in fits]), "n_imp1": fits[0].n}
                if model == "fracprobit":
                    a = rubin_scalar([f.ame for f in fits], [f.ame_var for f in fits])
                    row.update(ame=a.b, se_ame=a.se)
                out.append(row)
        print(f"{outcome}: done", flush=True)
    res = pd.DataFrame(out, columns=COLUMNS)
    res.to_csv(TABLES / "risky_share_python.csv", index=False, float_format="%.10g")
    print(res.to_string(index=False, float_format=lambda x: f"{x:.4f}"))


def run_compare():
    compare_tables(TABLES / "risky_share.csv", TABLES / "risky_share_python.csv", KEYS)


def run_table():
    cfg = load_profile("main")
    t = pd.read_csv(TABLES / "risky_share.csv").set_index(KEYS)
    prof = pd.read_csv(TABLES / "lambda_profile.csv")
    label = {"risky_share": "Risky share, participants (least squares)",
             "share_all": "Risky share, all households (fractional probit)",
             "risk_tolerance": "Risk tolerance (ordered probit)"}
    spec_label = {"main": f"main (`{cfg['pension_control']}`)", "thesis_controls": "thesis controls"}
    out = ["<!-- Written by code/02_analysis/15_risky_share.py from output/tables/risky_share.csv (Stata) and lambda_profile.csv. Do not edit by hand. -->", "",
           "Pooled sample, 1989-2019. Coefficient on the experienced return (standard error) and 95% interval: five "
           "implicates, Rubin's rules, robust standard errors. \"Chosen\" is the lambda with the highest log-likelihood "
           "summed over the five implicates in the row's own model under the main controls; \"thesis\" is the thesis "
           "lambda. \"Within 1.92\": the number of the grid's lambdas whose log-likelihood, as the mean over the five "
           "implicates, is within 1.92 of the best. The average marginal effect of the fractional probit is in the "
           "units of the share, as the least-squares coefficient is.", "",
           "| Outcome | Controls | Lambda | Coefficient | 95% interval | Average marginal effect | N (implicate 1) |",
           "| --- | --- | --- | --- | --- | --- | --- |"]
    for outcome in OUTCOMES:
        for spec in ("main", "thesis_controls"):
            for item in ("chosen", "thesis"):
                if (outcome, spec, item) not in t.index:
                    continue
                r = t.loc[(outcome, spec, item)]
                ame = "" if np.isnan(r.ame) else f"{r.ame:.3f} ({r.se_ame:.3f})"
                out.append(f"| {label[outcome]} | {spec_label[spec]} | {r['lambda']:.1f} ({item}) | {r.b:.3f} ({r.se:.3f}) | "
                           f"{r.lo:.2f} to {r.hi:.2f} | {ame} | {r.n_imp1:.0f} |")
    out += ["", "| Search | Chosen lambda | Within 1.92 | Log-likelihood at the thesis lambda, less the best |", "| --- | --- | --- | --- |"]
    for outcome, (_, _, _, key, _) in OUTCOMES.items():
        q = prof[(prof.outcome == outcome) & (prof.form == "power") & (prof["sample"] == "pooled")].sort_values("param")
        lam, m = q.param.to_numpy(), q.ll_sum5.to_numpy() / 5
        j, jt = int(np.argmax(m)), lambda_index(cfg[f"thesis_lambda_{key}"], cfg)
        out.append(f"| {label[outcome]} | {lam[j]:.1f} | {int((m >= m[j] - 1.92).sum())} of {len(m)} | {m[jt] - m[j]:.2f} |")
    (TABLES / "risky_share.md").write_text("\n".join(out) + "\n")
    print("\n".join(out))


if __name__ == "__main__":
    mode = sys.argv[1] if len(sys.argv) == 2 else ""
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    {"python": run_python, "compare": run_compare, "table": run_table}.get(mode, lambda: sys.exit(__doc__))()
