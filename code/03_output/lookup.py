"""Look-ups in output/tables, shared by the scripts of code/03_output.

Nothing here computes an estimate. L reads columns of the one row of an output table that matches a filter,
and stops if the filter does not match exactly one row; D derives a value from the tables (a ratio, a count,
a set of lambdas) and says how. Both carry a description of their source, which the exhibit map and the
comments of paper/numbers.tex print. The helpers below name the look-ups that several exhibits share.
"""
import sys
from pathlib import Path

import numpy as np
import pandas as pd

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "code" / "lib"))

from config import load_config  # noqa: E402

TABLES = ROOT / "output" / "tables"
CUTOFF = 1.92          # as in 13_lambda_rule.py: half the 95% point of a chi-squared with one degree of freedom

CFG = load_config()
_tables = {}


def table(name):
    if name not in _tables:
        _tables[name] = pd.read_csv(TABLES / name)
    return _tables[name]


class L:
    """Columns `cols` of the one row of an output table that matches `where` (lam= stands for lambda=)."""

    def __init__(self, name, cols, scale=1, **where):
        self.name, self.cols, self.scale = name, [cols] if isinstance(cols, str) else cols, scale
        self.where = {("lambda" if k == "lam" else k): v for k, v in where.items()}

    def values(self):
        d = table(self.name)
        keep = np.ones(len(d), dtype=bool)
        for key, value in self.where.items():
            keep &= np.isclose(d[key], value) if isinstance(value, float) else (d[key] == value).to_numpy()
        if keep.sum() != 1:
            raise LookupError(f"{self.name} {self.where}: {keep.sum()} rows")
        return [d.loc[keep, c].iloc[0] * self.scale for c in self.cols]

    def source(self):
        keys = ", ".join(f"{k}={v}" for k, v in self.where.items())
        return f"`{self.name}` [{keys}]: {', '.join(self.cols)}"


class D:
    """A value derived from the tables by a function; `text` says how."""

    def __init__(self, text, func):
        self.text, self.func = text, func

    def values(self):
        out = self.func()
        return list(out) if isinstance(out, (list, tuple)) else [out]

    def source(self):
        return self.text


# ---- look-ups used by several rows, macros and tables ----------------------------------------------------

def rep(spec, cols):
    return L("replicate_se.csv", cols, spec=spec)


def boot(sample, *stats, scale=1):
    return [L("bootstrap.csv", "value", scale=scale, sample=sample, stat=s) for s in stats]


def strength(item, stat, cols="est", scale=1, panel="standardised", model="split"):
    return L("strength.csv", cols, scale=scale, panel=panel, model=model, item=item, stat=stat)


def tests(sample, spec, item, cols, tab="gains_losses"):
    return L("tests_rubin.csv", cols, table=tab, sample=sample, spec=spec, item=item)


def chosen(outcome, sample, rule="sum5", form="power"):
    return L("lambda_choice.csv", "param", form=form, outcome=outcome, sample=sample, rule=rule)


def tstat(look):
    return D("t = coefficient / standard error", lambda: look.values()[0] / look.values()[1])


def profile(outcome, sample):
    d = table("lambda_profile.csv")
    return d[(d.form == "power") & (d.outcome == outcome) & (d["sample"] == sample)].sort_values("param")


def lambda_set(outcome, sample):
    """Grid points whose log-likelihood (mean of five implicates) is within CUTOFF of the best, as text."""
    def func():
        d = profile(outcome, sample)
        inside = (d.ll_sum5.max() - d.ll_sum5).to_numpy() / 5 <= CUTOFF
        lam, pieces, start = d.param.to_numpy(), [], None
        for i, ok in enumerate(inside):
            if ok and start is None:
                start = lam[i]
            if start is not None and (not ok or i == len(lam) - 1):
                end = lam[i] if ok else lam[i - 1]
                pieces.append(f"{start:.1f} to {end:.1f}" if end > start else f"{start:.1f}")
                start = None
        return "; ".join(pieces)
    return D(f"`lambda_profile.csv` [power, {outcome}, {sample}]: grid points within {CUTOFF} of the best "
             "(mean of five implicates)", func)


def implicate_optima(outcome, sample):
    def func():
        d = profile(outcome, sample)
        best = [d.param.iloc[int(np.argmax(d[f"ll_{m}"].to_numpy()))] for m in range(1, 6)]
        return [min(best), max(best)]
    return D(f"`lambda_profile.csv` [power, {outcome}, {sample}]: best grid point of each implicate", func)


def draw_groups():
    def func():
        d = table("bootstrap_draws.csv")
        lam = d.loc[d["sample"] == "post", "lam_sum5"].to_numpy()
        n = len(lam)
        return [n, (lam < 0).sum(), ((lam >= 0) & (lam <= 1)).sum(), (lam > 1).sum(), np.isclose(lam, 0).sum(),
                np.isclose(lam, CFG["lambda_min"]).mean()]
    return D("`bootstrap_draws.csv` [post]: lam_sum5, counted", func)


def form_gaps():
    def func():
        d = table("likelihoods.csv")
        d = d[d.table == "forms"].set_index(["sample", "form"]).ll_mean5
        return [d[s, f] - d[s, "power"] for f in ("exp", "hyp") for s in ("pooled", "pre", "post")]
    return D("`likelihoods.csv` [forms]: ll_mean5 minus that of the power form", func)


def segment_ratios(sample):
    def func():
        out = []
        for spec, last in (("halves", 2), ("thirds", 3), ("quarters", 4)):
            first = tests(sample, spec, "segment1", "b", "step_function").values()[0]
            out.append(tests(sample, spec, f"segment{last}", "b", "step_function").values()[0] / first)
        return out
    return D("`tests_rubin.csv` [step_function]: most recent segment / earliest segment", func)


def summary(tab, sample, variable, stat, scale=1, cols="value"):
    """A number of the summary statistics (21_summary.do); `sample` may be a wave."""
    return L("summary.csv", cols, scale=scale, table=tab, sample=str(sample), variable=variable, stat=stat)


def wave_rates(variable):
    """Per cent of households with an indicator, by wave: the wave with the highest rate, the rate there, and
    the rates of the first wave, the first post-2008 wave and the last wave."""
    def func():
        r = {w: summary("wave", w, variable, "mean", 100).values()[0] for w in CFG["waves"]}
        return [max(r, key=r.get), max(r.values()), r[CFG["waves"][0]], r[CFG["post_start"]], r[CFG["waves"][-1]]]
    return D(f"`summary.csv` [wave, {variable}, mean]: highest, first, first post-2008 and last wave", func)


def thesis(outcome, sample, col="b"):
    """A number as the thesis printed it (config/thesis_targets.csv)."""
    def func():
        t = pd.read_csv(ROOT / "config" / "thesis_targets.csv")
        r = t[(t.outcome == outcome) & (t["sample"] == sample)]
        if len(r) != 1:
            raise LookupError(f"thesis_targets.csv {outcome} {sample}: {len(r)} rows")
        return r[col].iloc[0]
    return D(f"`config/thesis_targets.csv` [{outcome}, {sample}]: {col}", func)


def config(*keys):
    return D("`config/config.do`: " + ", ".join(keys), lambda: [CFG[k] for k in keys])


WAVES = D("`config/config.do`: waves", lambda: [len(CFG["waves"]), CFG["waves"][0], CFG["waves"][-1]])
GRID = D("`config/config.do`: lambda_min, lambda_step, lambda_n",
         lambda: [CFG["lambda_min"], CFG["lambda_min"] + CFG["lambda_step"] * (CFG["lambda_n"] - 1),
                  CFG["lambda_step"], CFG["lambda_n"]])
