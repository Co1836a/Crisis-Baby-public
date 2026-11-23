"""Grid searches: the profile log-likelihood of every outcome, sample and weighting form (plan Step 1.3).

    python code/02_analysis/10_lambda_search.py [--python-experience] [outcome ...]

With no outcome named, every outcome in SEARCHES is searched and their rows in the two files are written
afresh. With outcomes named, only their rows are replaced, so the searches can be run one at a time (each takes
one to two minutes). Rows of outcomes that are not in SEARCHES are never touched: they belong to another script
(two_<profile>: the lambda pairs of the two-period model, 19_age_profiles.py search), which must be rerun
after any change that reruns these searches.

For each outcome and sample the model is refitted at every grid value of the parameter, on each of the
five implicates, with everything else re-estimated (warm starts along the grid). The model is the probit for
the participation outcomes; for Step 1.6, least squares for the risky share of participants (its
log-likelihood is the normal one, which ranks lambdas as the R-squared does), the fractional probit for the
risky share of all households, and the ordered probit for risk tolerance, on the pooled sample (thesis
Table 2 has no split for them). Two rules are recorded:
    imp1   the thesis rule: the grid point with the highest log-likelihood on implicate 1
    sum5   the Step 1.3 rule: the highest log-likelihood summed over the five implicates
Out: output/tables/lambda_profile.csv   every grid point: log-likelihood by implicate, mean coefficient
     output/tables/lambda_choice.csv    the chosen parameter by form, outcome, sample and rule; read by
                                        lambda_choice (code/lib/lambda.do) and code/lib/lambda_rule.py
Forms: power (the lambda grid of config/config.do) for every outcome in SEARCHES; exponential and
hyperbolic (their own grids, exp_* and hyp_* in config/config.do) for participation, for thesis Table 10.
Controls: the pension control in force (pension_control in config/config.do). The part_* searches are the
participation probit under each other pension control, for the robustness rows of Step 1.5
(14_pension_control), so that every row has the lambda its own specification chooses.
Weights are divided by their mean on the pooled sample of implicate 1, so log-likelihoods are on the scale
where weights average one. Ties go to the smaller parameter. A grid point where the experienced return
cannot be told from the year effects (exponential weights with a large decay rate) has a missing
log-likelihood and is never chosen.

The experienced returns are read from the Stata build (experience_lookup.dta, experience_forms.dta).
--python-experience builds them here instead, from returns_annual.dta, with the same formulas
(tests/test_experience.py and tests/test_forms.py check that the two agree); it is for trying a grid
before Stata has rebuilt the data. Run from the project root.
"""
import sys
import time
from functools import partial
from pathlib import Path
from typing import NamedTuple, Optional

import numpy as np
import pandas as pd

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "code" / "lib"))

from analysis_data import (BASE_COLUMNS, EDUC, PENSION_COLUMNS, PENSION_CONTROLS, check_lookup,   # noqa: E402
                           thesis_design)
from config import load_profile                                             # noqa: E402
from estimate import IMPLICATES, SAMPLES, add_weights, sample_mask          # noqa: E402
from experience import SHIFT, experience_table, form_grid, forms_table      # noqa: E402
from lambda_grid import profile_lambda                                      # noqa: E402
from models import fit_fracprobit, fit_ols, fit_oprobit                     # noqa: E402
from probit import fit_probit                                               # noqa: E402

TABLES = ROOT / "output" / "tables"
STUB = {"power": "A", "exp": "exp", "hyp": "hyp"}


class Search(NamedTuple):
    column: str                      # outcome column
    forms: tuple = ("power",)        # weighting forms searched
    pension: Optional[str] = None    # pension control; None = the one in force
    model: str = "probit"            # probit, ols, fracprobit or oprobit
    samples: tuple = tuple(SAMPLES)
    participants: bool = False       # stock-market participants only


SEARCHES = {"participation": Search("stock_participation", ("power", "exp", "hyp")),
            "taxable": Search("taxable_participation"),
            "retirement": Search("retirement_participation"),
            **{f"part_{p}": Search("stock_participation", pension=p) for p in PENSION_CONTROLS},
            "risky_share": Search("risky_share", model="ols", samples=("pooled",), participants=True),
            "share_all": Search("risky_share", model="fracprobit", samples=("pooled",)),
            "risk_tolerance": Search("risktol", model="oprobit", samples=("pooled",))}
# The estimators (no covariance: the search needs the log-likelihood only). The ordered probit has no
# constant: its cut points take that place.
FITS = {"probit": fit_probit, "ols": partial(fit_ols, robust=False),
        "fracprobit": partial(fit_fracprobit, robust=False), "oprobit": partial(fit_oprobit, robust=False)}


def searches_for(cfg, names=None):
    """The searches to run: every outcome in SEARCHES, or those named. The part_* search of the pension
    control in force would repeat `participation`, so it is left out."""
    same = f"part_{cfg['pension_control']}"
    if names and same in names:
        sys.exit(f"{same} is the pension control in force: its search is `participation`")
    return {o: SEARCHES[o] for o in (names or SEARCHES) if o != same}


def load_with_experience(cfg, python_experience, outcomes):
    """Household rows with every grid column of every form."""
    derived = cfg["derived"]
    educ = [f"educ_{e}_{cfg['educ_coding']}" for e in EDUC]
    outcomes = ["risk_tolerance" if c == "risktol" else c for c in outcomes]
    extra = [c for c in dict.fromkeys(list(outcomes) + PENSION_COLUMNS) if c not in BASE_COLUMNS]
    df = pd.read_stata(derived / "scf_households.dta", columns=BASE_COLUMNS + educ + extra, convert_categoricals=False)
    df = df.rename(columns={f"educ_{e}_{cfg['educ_coding']}": f"educ_{e}" for e in EDUC})
    if "risk_tolerance" in df:
        df["risktol"] = risk_tolerance_scale(df.risk_tolerance, cfg)
    df["implicate"] = (df.y1 % 10).astype(int)
    grids = {form: form_grid(cfg, form) for form in STUB}
    if python_experience:
        r = pd.read_stata(derived / "returns_annual.dta").dropna(subset=["real_return"])
        returns = pd.Series(r.real_return.to_numpy(float), index=r.year.astype(int))
        ages, shift = range(cfg["age_min"], cfg["age_max"] + 1), SHIFT[cfg["return_timing"]]
        lookup = experience_table(returns, cfg["waves"], ages, grids["power"], shift)
        forms = forms_table(returns, cfg["waves"], ages, [], {f: grids[f] for f in ("exp", "hyp")}, shift)
    else:
        check_lookup(cfg, derived)                 # stops if Stata has not rebuilt since the grid changed
        lookup = pd.read_stata(derived / "experience_lookup.dta")
        forms = pd.read_stata(derived / "experience_forms.dta")
    cols = {form: [f"{STUB[form]}_{j}" for j in range(len(grids[form]))] for form in STUB}
    lookup = lookup[["year", "age"] + cols["power"]].merge(forms[["year", "age"] + cols["exp"] + cols["hyp"]],
                                                           on=["year", "age"], validate="one_to_one")
    df = df.merge(lookup, on=["year", "age"], how="left", validate="many_to_one")
    assert not df[cols["power"]].isna().any().any()
    return add_weights(df.sort_values(["year", "y1"]).reset_index(drop=True)), grids, cols


def risk_tolerance_scale(x3014, cfg):
    """X3014 runs from 1 (substantial risk) to 4 (no risk). The corrected scale is reversed, so that higher
    means more tolerant; the thesis regression used the question as asked (audit, problem 2)."""
    if cfg["risk_scale"] not in ("thesis", "corrected"):
        raise ValueError("risk_scale must be thesis or corrected")
    return 5 - x3014 if cfg["risk_scale"] == "corrected" else x3014


def search(cfg, python_experience=False, searches=None):
    searches = searches_for(cfg) if searches is None else searches
    df, grids, cols = load_with_experience(cfg, python_experience, [s.column for s in searches.values()])
    profiles, choices = [], []
    for outcome, (column, forms, pension, model, samples, participants) in searches.items():
        pension = cfg["pension_control"] if pension is None else pension
        for sample in samples:
            mask = sample_mask(df, sample, cfg)
            if participants:
                mask = mask & (df.stock_participation == 1)
            parts = []
            for m in IMPLICATES:
                d = df[(df.implicate == m) & mask]
                Xb, _, rows = thesis_design(d, pension)
                assert rows.all()
                parts.append((d, Xb[:, :-1] if model == "oprobit" else Xb))
            for form in forms:
                t0 = time.time()
                grid = grids[form]
                ll, beta = np.empty((5, len(grid))), np.empty((5, len(grid)))
                for i, (d, Xb) in enumerate(parts):
                    prof = profile_lambda(d[column].to_numpy(float), Xb, d[cols[form]].to_numpy(float), d.w.to_numpy(float),
                                          skip_singular=True, fit=FITS[model])
                    ll[i], beta[i] = prof.loglik, prof.beta
                total = ll.sum(axis=0)                      # missing where any implicate is not identified
                if np.isnan(total).all() or np.isnan(ll[0]).all():
                    raise RuntimeError(f"{form}, {outcome}, {sample}: no grid point is identified")
                for j, par in enumerate(grid):
                    profiles.append({"form": form, "outcome": outcome, "sample": sample, "param": round(float(par), 10),
                                     **{f"ll_{m}": ll[m - 1, j] for m in IMPLICATES},
                                     "ll_sum5": total[j], "beta_mean5": beta[:, j].mean()})
                for rule, j in (("imp1", int(np.nanargmax(ll[0]))), ("sum5", int(np.nanargmax(total)))):
                    choices.append({"form": form, "outcome": outcome, "sample": sample, "rule": rule,
                                    "param": round(float(grid[j]), 10), "at_grid_edge": int(j in (0, len(grid) - 1)),
                                    "ll_imp1": ll[0, j], "ll_sum5": total[j]})
                print(f"{outcome:14s} {sample:7s} {form:6s} imp1 {choices[-2]['param']:5.2f}  sum5 {choices[-1]['param']:5.2f}"
                      f"   {time.time() - t0:5.1f} s", flush=True)
    return pd.DataFrame(profiles), pd.DataFrame(choices)


def update(old_path, new, outcomes, drop=()):
    """`new` with the rows of the other outcomes kept from the file, in the order of SEARCHES. Outcomes in
    `drop` are not kept (the part_* rows of the pension control in force, left over from another setting)."""
    if old_path.exists():
        old = pd.read_csv(old_path)
        new = pd.concat([old[~old.outcome.isin(list(outcomes) + list(drop))], new], ignore_index=True)
    order = {o: i for i, o in enumerate(SEARCHES)}
    return new.sort_values("outcome", key=lambda c: c.map(order), kind="stable").reset_index(drop=True)


if __name__ == "__main__":
    args = sys.argv[1:]
    python_experience = "--python-experience" in args
    outcomes = [a for a in args if a != "--python-experience"]
    if set(outcomes) - set(SEARCHES):
        sys.exit(__doc__)
    cfg = load_profile("main")
    todo = searches_for(cfg, outcomes)
    profiles, choices = search(cfg, python_experience=python_experience, searches=todo)
    same = [f"part_{cfg['pension_control']}"]
    replaced = outcomes or list(SEARCHES)
    profiles = update(TABLES / "lambda_profile.csv", profiles, replaced, drop=same)
    choices = update(TABLES / "lambda_choice.csv", choices, replaced, drop=same)
    profiles.to_csv(TABLES / "lambda_profile.csv", index=False, float_format="%.10g")
    choices.to_csv(TABLES / "lambda_choice.csv", index=False, float_format="%.10g")
    print(choices.to_string(index=False))
