"""Which lambda a table uses (plan Step 1.3; Stata twin: lambda_choice in code/lib/lambda.do).

config/config.do sets lambda_rule:
  thesis   the lambdas of the May 2026 thesis (thesis_lambda_* in config.do), as in the bridge table.
           The alternative weighting forms have no thesis value in config; they use the parameter that is
           best on implicate 1, which is how the thesis chose it.
  sum5     the grid point with the highest log-likelihood summed over the five implicates, for each
           outcome and sample, read from output/tables/lambda_choice.csv (written by
           code/02_analysis/10_lambda_search.py).
"""
from pathlib import Path

import pandas as pd

ROOT = Path(__file__).resolve().parents[2]
CHOICE_FILE = ROOT / "output" / "tables" / "lambda_choice.csv"
THESIS_KEY = {"taxable": "account", "retirement": "account", "risky_share": "share", "share_all": "share",
              "risk_tolerance": "risk"}


def chosen_lambda(cfg, outcome, sample, form="power", searched=False, path=CHOICE_FILE):
    """searched=True always reads the grid search, also for the power form under the thesis rule (then the
    lambda that is best on implicate 1 of the data as they are now, not the value printed in the thesis)."""
    rule = cfg["lambda_rule"]
    if rule not in ("thesis", "sum5"):
        raise ValueError("lambda_rule must be thesis or sum5")
    if rule == "thesis" and form == "power" and not searched:
        return float(cfg[f"thesis_lambda_{THESIS_KEY.get(outcome, sample)}"])
    table = pd.read_csv(path)
    row = table[(table.form == form) & (table.outcome == outcome) & (table["sample"] == sample)
                & (table.rule == ("imp1" if rule == "thesis" else "sum5"))]
    if len(row) != 1:
        raise KeyError(f"{path.name} has no single row for {form}, {outcome}, {sample}, rule {rule}")
    return float(row["param"].iloc[0])
