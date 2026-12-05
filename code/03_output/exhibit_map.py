"""Writing-sample version 1, step A1 (decision 112): the map from the thesis to its replacement.

    python code/03_output/exhibit_map.py          writes docs/exhibit_map.md
    python code/03_output/exhibit_map.py check    also lists numbers in the thesis text that no row covers

Every table, figure and in-text number of the thesis (paper/Initial Latex/main (6).tex) gets one row: the
file and row of output/tables that replaces it, "dropped", or "to add" (no source yet). No value of the
"version 1" column is typed: each is looked up in output/tables (or config/config.do) when this script runs,
and a look-up that does not find exactly one row stops the script. The thesis numbers in the first column
are typed from the thesis; the check mode confirms that each one stands on the line the row names.

Kinds of row
    replaced   the number exists in output/tables; the look-up is the source
    config     a structural number (waves, grid, ages) read from config/config.do
    add        no source in output/tables yet; step A2 has to produce it
    dropped    the passage goes, with the reason
    cite       a number from the literature: typed once, in paper/numbers_literature.tex, and checked
               against the published source (decision 80 for Malmendier and Nagel)
    text       wording to change, no number of ours
"""
import re
import sys
from pathlib import Path

import numpy as np
import pandas as pd

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "code" / "lib"))

from config import load_config  # noqa: E402

TABLES = ROOT / "output" / "tables"
THESIS = ROOT / "paper" / "Initial Latex" / "main (6).tex"
OUT = ROOT / "docs" / "exhibit_map.md"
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


# ---- look-ups used by several rows -------------------------------------------------------------------------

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


def config(*keys):
    return D("`config/config.do`: " + ", ".join(keys), lambda: [CFG[k] for k in keys])


WAVES = D("`config/config.do`: waves", lambda: [len(CFG["waves"]), CFG["waves"][0], CFG["waves"][-1]])
GRID = D("`config/config.do`: lambda_min, lambda_step, lambda_n",
         lambda: [CFG["lambda_min"], CFG["lambda_min"] + CFG["lambda_step"] * (CFG["lambda_n"] - 1),
                  CFG["lambda_step"], CFG["lambda_n"]])

BETA_POOLED = ("{:.3f} ({:.3f}), t = {:.2f}, at lambda {:.1f}",
               [rep("participation_pooled", ["b", "se_rep"]), tstat(rep("participation_pooled", ["b", "se_rep"])),
                rep("participation_pooled", "lambda")])
AME = ("before 2008: marginal effect {:.3f} ({:.3f}); p10-p90 gap of the experienced return {:.1f} points; "
       "standardised effect {:.1f} points ({:.1f}), {:.1f} to {:.1f} with lambda searched",
       [strength("own", "ame_pre", ["est", "se_rep"]), strength("own", "spread_pre", scale=100),
        strength("own", "delta_pre", ["est", "se_rep"], scale=100),
        *[strength("search", s, scale=100, panel="bootstrap") for s in ("delta_pre_p2.5", "delta_pre_p97.5")]])
LAMBDA_POOLED = ("{:.1f}; within 1.92 of the best: {}; bootstrap 95% range {:.1f} to {:.1f}",
                 [chosen("participation", "pooled"), lambda_set("participation", "pooled"),
                  *boot("pooled", "lam_sum5_p2.5", "lam_sum5_p97.5")])
LAMBDA_PRE = ("{:.1f}; within 1.92 of the best: {}; bootstrap 95% range {:.1f} to {:.1f}",
              [chosen("participation", "pre"), lambda_set("participation", "pre"),
               *boot("pre", "lam_sum5_p2.5", "lam_sum5_p97.5")])
LAMBDA_POST = ("of {:,.0f} draws, {:.0f} choose lambda below 0, {:.0f} from 0 to 1 and {:.0f} above 1 ({:.0f} "
               "exactly 0); {:.1%} sit on the lower edge of the grid; 95% range {:.1f} to {:.2f}; in the full "
               "sample, within 1.92 of the best: {}",
               [draw_groups(), *boot("post", "lam_sum5_p2.5", "lam_sum5_p97.5"),
                lambda_set("participation", "post")])
CI_POST = ("{:.2f} to {:.2f} with lambda searched; {:.2f} to {:.2f} at the fixed lambda of {:.1f}",
           [*boot("post", "beta_chosen_p2.5", "beta_chosen_p97.5", "beta_full_p2.5", "beta_full_p97.5"),
            chosen("participation", "post")])
GAINS = ("gains {:.3f} ({:.3f}), losses {:.3f} ({:.3f}); gains minus losses {:.3f} ({:.3f}), 95% interval "
         "{:.2f} to {:.2f}, p = {:.3f}",
         [tests("pooled", "asymmetric", "gains", ["b", "se"]), tests("pooled", "asymmetric", "losses", ["b", "se"]),
          tests("pooled", "asymmetric", "gains_minus_losses", ["b", "se", "lo", "hi", "p"])])
ACCOUNT = ("taxable {:.3f} ({:.3f}) at lambda {:.1f}; retirement {:.3f} ({:.3f}) at lambda {:.1f}; different "
           "lambdas, so not comparable as they stand (decision 70)",
           [rep("taxable_pooled", ["b", "se_rep", "lambda"]), rep("retirement_pooled", ["b", "se_rep", "lambda"])])
IMPLICATES = ("best lambda of the five implicates: {:.1f} to {:.1f}; five implicates summed: {:.1f}; coefficient "
              "at the two neighbouring grid points: {:.3f} and {:.3f}",
              [implicate_optima("participation", "pooled"), chosen("participation", "pooled"),
               L("lambda_rule.csv", "b", outcome="participation", sample="pooled", item="below"),
               L("lambda_rule.csv", "b", outcome="participation", sample="pooled", item="above")])
CLUSTER = ("model {:.3f}, clustered {:.3f} (ratio {:.2f}); the main standard error is the replicate-weight one, "
           "{:.3f}",
           [rep("participation_pooled", ["se_model", "se_cluster"]),
            D("ratio", lambda: rep("participation_pooled", "se_cluster").values()[0]
              / rep("participation_pooled", "se_model").values()[0]),
            rep("participation_pooled", "se_rep")])

T4 = "Table 4 is dropped (decision 112)"
T5 = "Table 5 and Figure 8 are dropped (decision 112)"
WHY = "plan Step 1.8: say that the effect changed, not why"
D113 = "decision 113"

# ---- the map ----------------------------------------------------------------------------------------------
# Each row: (lines of main (6).tex, thesis text, kind, version-1 template or text, look-ups, note)

ROWS = []


def section(title):
    ROWS.append(title)


def row(lines, thesis, kind, template="", looks=(), note=""):
    ROWS.append((lines, thesis, kind, template, list(looks), note))


def use(lines, thesis, shared, note="", kind="replaced"):
    row(lines, thesis, kind, shared[0], shared[1], note)


section("Title page and abstract")
row((40, 48), "cover page (candidate number, course, word count)", "text",
    "a dated title page that names the paper as the thesis, revised and corrected (decision 112)")
row(62, "eleven waves, 1989-2019", "config", "{} waves, {}-{}", [WAVES])
use(62, "1.83 points of participation per point of experienced return; 8.1 pp gap between p10 and p90 (pooled)",
    AME, "the pre-2008 values replace the pooled ones (" + D113 + ")")
use(62, "pooled lambda 1.0", LAMBDA_POOLED)
row(62, "Malmendier and Nagel's lambda of approximately 1.3", "cite")
row(62, '"does not extend to the risky asset share or self-reported risk tolerance"', "replaced",
    "risky share of participants {:.3f} ({:.3f}) at lambda {:.1f}; risk tolerance {:.3f} ({:.3f}) at lambda {:.1f}: "
    "risk tolerance now replicates and returns to the main table (decision 112)",
    [rep("risky_share_pooled", ["b", "se_rep", "lambda"]), rep("risk_tolerance_pooled", ["b", "se_rep", "lambda"])])
use(62, "pre-crisis lambda 1.2", LAMBDA_PRE)
use(62, "post-2008 bootstrap: lambda about 2.5 in 51% of draws, 0 in 42%, 7% elsewhere", LAMBDA_POST)
use(62, "post-2008 coefficient: bootstrap 95% interval -5.70 to 8.83", CI_POST)
row(62, 'placebo break dates: LR statistics "within a narrow range of the 2008 value"', "dropped", T4)
use(62, "gains 8.06, losses 7.87; p = 0.876 for equality", GAINS,
    "model (robust) standard errors: decision 91")
use(62, '"more strongly through retirement than taxable participation, with both channels weakening post-2008"',
    ACCOUNT, "after 2008 the split cannot be read: the claim goes")

section("1. Introduction")
row(75, "Malmendier and Nagel's sample, 1960 to 2007", "cite")
row(75, '2008: "roughly 37 per cent" off the real value of the S&P 500', "add",
    "the real return of 2008 from `data/derived/returns_annual.dta`, written to `paper/numbers.tex`")
row(77, "eleven waves, 1989 to 2019", "config", "{} waves, {} to {}", [WAVES])
use(79, "beta = 7.99, t = 4.73", BETA_POOLED)
use(79, "1.83 percentage points; 8.1 pp gap", AME, D113)
use(79, "pooled lambda 1.0", LAMBDA_POOLED)
row(79, "approximately 1.3 (Malmendier and Nagel)", "cite")
use(81, "pre-crisis lambda 1.2", LAMBDA_PRE)
use(81, "lambda about 2.5 in 51% of resamples, 0 in 42%", LAMBDA_POST)
use(81, "bootstrap interval -5.70 to 8.83", CI_POST)
row(81, 'placebo sentence; "not portable to narrow cohort- or education-specific subsamples"', "dropped",
    "Tables 4 and 5 are dropped (decision 112)")
use(83, "gains 8.06, losses 7.87; Wald p = 0.876", GAINS)
row(83, "retirement 6.29 (t = 3.62); taxable 3.28 (t = 1.95)", "replaced",
    "retirement {:.3f} (t = {:.2f}) at lambda {:.1f}; taxable {:.3f} (t = {:.2f}) at lambda {:.1f}",
    [rep("retirement_pooled", "b"), tstat(rep("retirement_pooled", ["b", "se_rep"])), rep("retirement_pooled", "lambda"),
     rep("taxable_pooled", "b"), tstat(rep("taxable_pooled", ["b", "se_rep"])), rep("taxable_pooled", "lambda")])

section("2. Literature review")
row(92, "75 per cent of households without stocks in 1983; 50 per cent (trust)", "cite")
row(96, "1960 to 2007; lambda of about 1.2-1.7 (Malmendier and Nagel)", "cite")
row(98, "0.8 per cent (Malmendier and Shen)", "cite")
row(100, "0.6-percentage-point (Giglio and others)", "cite")

section("3. Data")
row(115, "eleven waves, 1989 to 2019; twelve years of post-crisis data; sample begins in 1989", "config",
    "{} waves, {} to {}", [WAVES])
row(117, "five implicates; heads aged 25-75", "config", "ages {} to {}", [config("age_min", "age_max")])
row(119, "risk tolerance coded from 1 (no risk) to 4 (substantial risk)", "text",
    "stays: it is now true of the variable in the regression (risk_scale = corrected)")
row(121, "constant September 2019 dollars, CPI-U-RS; winsorised at the 1st and 99th percentiles", "text",
    "dollars of the Fed's extract ({}), not deflated again; winsorising stays (`02_clean_scf.do`)",
    [config("extract_vintage")])
row(123, "Shiller's data from 1871; histories of up to 75 years", "config", "oldest head {}", [config("age_max")])
row(130, "44,473 household-implicate observations per wave; eleven surveys, 1989 and 2019; ages 25 to 75", "replaced",
    "{:,.0f} households in implicate 1 (sentence reworded: plan Step 1.8)", [rep("participation_pooled", "n_imp1")])
row(132, "mean age 48.4; liquid assets $39,303 (median $7,469); income $149,099 (median $101,573)", "add",
    "new Table 1. Mean income is already in the bridge table: ${:,.0f}",
    [L("bridge_table.csv", "b", profile="vintage", outcome="mean_real_income", sample="pooled")])
row(132, "participation 54.1 per cent", "replaced", "{:.1%}",
    [L("bridge_table.csv", "b", profile="vintage", outcome="mean_stock_participation", sample="pooled")])
row(132, "34.2 per cent, 1960-2007; 0.071 and 0.900; 1.826 (Malmendier and Nagel)", "cite")
row(132, "by wave: participation 60.8% (2001), 55.5% (2019); taxable 33.5% (2001), about 20 per cent (2010); 1980",
    "add", "participation rates by wave, in the file behind the new Table 1")
row(132, "risky share: mean 0.450, p10 0.075, p90 0.880; risk tolerance 1.87", "add", "new Table 1")
row(134, "experienced return at lambda 1.5: mean 8.1 per cent, p10 6.1, p90 10.5", "add",
    "new Table 1, at the pooled lambda. The p10-p90 gap by period exists: {:.4f} before, {:.4f} after 2008",
    [strength("own", "spread_pre"), strength("own", "spread_post")])
row(134, "6.2 to 11.9 per cent (Malmendier and Nagel); 1989; 1930s through the 1960s", "cite")
row(171, "correlation 0.801 (old minus young, by wave); ages 60 and 40", "add",
    "written to `paper/numbers.tex` by the script that redraws Figure 1")
row(182, "Figure 2 described at lambda 1.5 (peak in 2001; 1990s; 2010 onward; 2019)", "text",
    "to rewrite from the redrawn figure, drawn at the pooled chosen lambda (" + D113 + ")")

section("4. Empirical strategy")
row(208, "lambda of 1.1 to 1.7 (Malmendier and Nagel); lambda = 0", "cite")
row(214, "49 age dummies (26-74, 25 omitted); eleven survey-year dummies; 22 wealth-year interactions", "config",
    "ages {} to {}; {} waves; parameters of the pooled probit: {:.0f}",
    [config("age_min", "age_max"), D("waves", lambda: len(CFG["waves"])),
     L("likelihoods.csv", "k", table="forms", sample="pooled", form="power")])
row(214, "controls: DC/IRA holding; share of liquid assets in DC/IRA for the two other outcomes", "text",
    "eligibility for an employer plan (pension_control = {}); the share is dropped (decision 74)",
    [config("pension_control")])
row(220, "grid from 0.0 to 5.0 in steps of 0.1 (51 points)", "config", "{} to {:.0f} in steps of {} ({} points)", [GRID])
row(224, "1989-2007 and 2010-2019; 2008-2009; 2007", "config", "post-2008 waves start in {}", [config("post_start")])
row(228, "placebo break dates 1998, 2001, 2013", "dropped", T4)
row(236, "Pension Protection Act of 2006 (third extension)", "text", "stays as motivation; no number of ours")

section("5.1 Baseline grid search")
row(247, "grid [0, 5] in steps of 0.1, first implicate", "config",
    "{} to {:.0f} in steps of {} ({} points); rule: {}", [GRID, config("lambda_rule")])
row(249, "lambda 1.0 on implicate 1", "replaced", "{:.1f} (five implicates summed); implicate 1 alone {:.1f}",
    [chosen("participation", "pooled"), chosen("participation", "pooled", rule="imp1")])
row(249, "pseudo R2 0.409", "dropped", "pseudo R2 is not reported (" + D113 + ")")
use(249, "footnote 1: implicate optima in [1.0, 1.3], average-log-likelihood optimum 1.2 (1.0 in the main text); "
    '"less than ten per cent"', IMPLICATES)
row(249, "approximately 1.3 (Malmendier and Nagel)", "cite")
row(260, "risky share: nominal optimum 4.0, lambda = 0.0 used", "replaced", "chosen lambda {:.1f}; within 1.92: {}",
    [chosen("risky_share", "pooled"), lambda_set("risky_share", "pooled")])
row(262, "risk tolerance: optimum 2.4, lambda = 1.5 used", "replaced", "chosen lambda {:.1f}; within 1.92: {}",
    [chosen("risk_tolerance", "pooled"), lambda_set("risk_tolerance", "pooled")])
row(262, "1.4-1.7 (Malmendier and Nagel)", "cite")

section("5.2 Baseline regression results")
row((326, 330), "implicate-1 coefficients 7.621, -0.250, -1.345", "dropped",
    "estimates on implicate 1 alone are no longer reported")
use(326, "7.991 (s.e. 1.689, t = 4.73, p < 0.01), lambda = 1.0", BETA_POOLED)
use(326, 'marginal effect 1.830 ("approximately 1.8"); p10-p90 spread about 4.4 pp; gap 8.1 pp', AME, D113)
use(326, "footnote 2: s.e. 1.689 to 1.840 when clustered (ratio 1.09); footnote 13 of the original", CLUSTER)
row(326, "pseudo R2 0.409", "dropped", "pseudo R2 is not reported (" + D113 + ")")
row(326, "DC pension coefficient 1.693", "replaced",
    "eligibility coefficient {:.3f} ({:.3f}); the thesis control on the corrected data: {:.3f}",
    [L("pension_control.csv", ["b_control", "se_control"], table="coef", spec="eligibility", sample="pooled",
       item="own_lambda"),
     L("pension_control.csv", "b_control", table="coef", spec="thesis", sample="pooled", item="main_lambda")])
row(328, "-0.171 (s.e. 0.220, t = -0.78), lambda = 0.0", "replaced",
    "participants: {:.3f} ({:.3f}) at lambda {:.1f}, 95% interval {:.2f} to {:.2f} (a description: selected sample, "
    "lambda searched); all households, zeros included: {:.3f} ({:.3f}) at lambda {:.1f}",
    [rep("risky_share_pooled", ["b", "se_rep", "lambda", "lo_rep", "hi_rep"]),
     rep("share_all_pooled", ["b", "se_rep", "lambda"])])
row(328, "R2 0.282; DC/IRA share coefficient 0.369", "dropped", "the control is dropped (decision 74); R2 is not reported (" + D113 + ")")
row(330, "-1.328 (s.e. 1.031, t = -1.29), lambda = 1.5", "replaced",
    "{:.3f} ({:.3f}) at lambda {:.1f}, 95% interval {:.2f} to {:.2f}; with the thesis controls {:.3f}",
    [rep("risk_tolerance_pooled", ["b", "se_rep", "lambda", "lo_rep", "hi_rep"]),
     L("risky_share.csv", "b", outcome="risk_tolerance", spec="thesis_controls", item="chosen")])
row(332, "footnote 3: without the DC control 6.718 (1.576), t = 4.26; pre 9.57 (t = 4.61); post -0.89 (t = -0.40)",
    "replaced", "no account-plan control, at the main lambdas: pooled {:.3f} ({:.3f}), before {:.3f} ({:.3f}), "
    "after 2008 {:.3f} ({:.3f})",
    [L("pension_control.csv", ["b", "se"], table="coef", spec="none", sample=s, item="main_lambda")
     for s in ("pooled", "pre", "post")], "model (robust) standard errors")

section("5.3 Parameter stability (before and after 2008)")
row(339, "N = 23,686 (1989 to 2007) and 20,787 (2010 to 2019); 2008 or 2009", "replaced", "{:,.0f} and {:,.0f}",
    [rep("participation_pre", "n_imp1"), rep("participation_post", "n_imp1")])
row(341, "lambda 1.2; 8.985 (s.e. 2.199, t = 4.09, p < 0.01)", "replaced",
    "lambda {:.1f}; {:.3f} ({:.3f}), t = {:.2f}; 95% interval with lambda searched {:.2f} to {:.2f}",
    [rep("participation_pre", ["lambda", "b", "se_rep"]), tstat(rep("participation_pre", ["b", "se_rep"])),
     *boot("pre", "beta_chosen_p2.5", "beta_chosen_p97.5")])
row(341, "marginal effect 2.187 (s.e. 0.535, t = 4.09)", "replaced", "{:.3f} ({:.3f})",
    [strength("own", "ame_pre", ["est", "se_rep"])])
row(341, "footnote 4: why the pooled optimum (1.0) differs from the pre-crisis one (1.2); peaks near 0 and 2.5",
    "replaced", "pooled {:.1f}, before 2008 {:.1f}: one grid step apart; footnote to shorten or drop",
    [chosen("participation", "pooled"), chosen("participation", "pre")])
row(343, "lambda 0.0; 3.410 (s.e. 2.538, t = 1.34)", "replaced",
    "chosen lambda {:.1f}: {:.3f} ({:.3f}), never quoted without the searched-lambda interval {:.2f} to {:.2f}; "
    "at lambda 0: {:.3f} ({:.3f}, model s.e.)",
    [rep("participation_post", ["lambda", "b", "se_rep"]), *boot("post", "beta_chosen_p2.5", "beta_chosen_p97.5"),
     L("lambda_rule.csv", ["b", "se"], outcome="participation", sample="post", item="thesis")])
row(343, 'marginal effect 0.705 (s.e. 0.524, t = 1.34), "one-third of the pre-2008 value"', "replaced",
    "{:.3f} ({:.3f}) at lambda {:.1f}; standardised effect {:.1f} points after against {:.1f} before 2008; "
    "difference with lambda searched {:.1f} to {:.1f}, smaller after 2008 in {:.1%} of draws",
    [strength("own", "ame_post", ["est", "se_rep", "lambda"]), strength("own", "delta_post", scale=100),
     strength("own", "delta_pre", scale=100),
     *[strength("search", s, scale=100, panel="bootstrap") for s in ("delta_diff_p2.5", "delta_diff_p97.5")],
     strength("search", "delta_diff_share_below_0", panel="bootstrap")])
row(343, "footnote 5: pseudo R2 0.461 against 0.370; DC coefficient 1.910 against 1.551", "replaced",
    "eligibility coefficient {:.3f} before, {:.3f} after 2008; pseudo R2 is not reported (" + D113 + ")",
    [L("pension_control.csv", "b_control", table="coef", spec="eligibility", sample=s, item="own_lambda")
     for s in ("pre", "post")])
use(343, "51 per cent around 2.5, 42 per cent at the low mode, 7 per cent elsewhere; pre-crisis 1.2", LAMBDA_POST)
use(343, "s.e. 2.538 conditional on lambda = 0; bootstrap interval -5.70 to 8.83", CI_POST)
row(388, "LR = 162.01", "replaced",
    "{:.2f} (mean of five implicates; {:.2f} on implicate 1), {:.0f} extra parameters; kept as a description",
    [L("likelihoods.csv", ["ll_mean5", "ll_imp1", "k"], table="split_lr", sample="all", form="power")])
row(390, 'footnote 6: "population-weighted ... tens of millions"', "text",
    "rewritten: weights normalised to mean one (wgt_norm); a pseudo-likelihood with lambda searched, so no "
    "chi-squared distribution")
row(410, "rho = 0.778 before, 0.682 after 2008", "add", "written by the script that redraws Figure 7")

section("5.4 Placebo break tests")
row((426, 456), "the whole subsection: LR 159.36, 148.70, 162.01, 127.61 (127.6 to 162.0; 159.4); lambdas 3.4, 3.4, "
    "1.2, 1.0 before and 1.5, 0.2, 0.0, 2.1 after each cut (1998, 2001, 2008, 2013; 2010; 2009)", "dropped",
    T4 + "; step (3) of decision 111 replaces it later")

section("5.5 Heterogeneity in lambda")
row((463, 568), "the whole subsection: rolling three-wave windows (0.6 to 3.1; 0.1, 0.3; 2.1), wealth quartiles "
    "(1.3, 0.9, 0.9, 1.4; 6.6 to 7.8), birth cohorts and education (25.9, -4.57, -8.05, 2,912, 20.7, -2.79, 12.1, "
    "15.5)", "dropped", T5 + "; step (3) of decision 111 replaces it later")

section("5.6 Asymmetric learning (gains and losses)")
row(575, "lambda = 1.0 for gains and losses", "replaced",
    "{:.1f}: the lambda of the participation probit of the same sample (decision 71)",
    [tests("pooled", "asymmetric", "gains", "lambda")])
row(575, "footnote 7: a separate grid search for the asymmetric model gives 1.0", "dropped",
    "no separate search is run (decision 71: the symmetric model is then the nested null)")
use(577, "symmetric baseline 7.991 (s.e. 1.689)", BETA_POOLED)
row(577, "gains 8.056 (s.e. 3.142, t = 2.56); losses 7.869 (s.e. 4.608, t = 1.71); ratio 0.98", "replaced",
    "gains {:.3f} ({:.3f}), t = {:.2f}; losses {:.3f} ({:.3f}), t = {:.2f}; ratio {:.2f}",
    [tests("pooled", "asymmetric", "gains", ["b", "se", "stat"]), tests("pooled", "asymmetric", "losses", ["b", "se", "stat"]),
     D("losses / gains", lambda: tests("pooled", "asymmetric", "losses", "b").values()[0]
       / tests("pooled", "asymmetric", "gains", "b").values()[0])], "model (robust) standard errors: decision 91")
row(577, "both zero: chi2 = 21.72, p < 0.0001", "replaced", "F = {:.2f} on ({:.0f}, {:.0f}), p = {:.4f}",
    [tests("pooled", "asymmetric", "joint_zero", ["stat", "df1", "df2", "p"])], "D1 of Li, Raghunathan and Rubin")
row(577, "equality: chi2 = 0.024, p = 0.876", "replaced",
    "gains minus losses {:.3f} ({:.3f}), t = {:.2f}, p = {:.3f}, 95% interval {:.2f} to {:.2f}: no evidence of "
    "asymmetry, but moderate asymmetry cannot be ruled out",
    [tests("pooled", "asymmetric", "gains_minus_losses", ["b", "se", "stat", "p", "lo", "hi"])])
row(577, "pseudo R2 0.409", "dropped", "pseudo R2 is not reported (" + D113 + ")")
row(619, "pre-2008: gains 9.732 (s.e. 3.960, t = 2.46); losses 5.702 (s.e. 8.342, t = 0.68)", "replaced",
    "gains {:.3f} ({:.3f}), losses {:.3f} ({:.3f}); difference {:.3f} ({:.3f}), 95% interval {:.2f} to {:.2f}",
    [tests("pre", "asymmetric", "gains", ["b", "se"]), tests("pre", "asymmetric", "losses", ["b", "se"]),
     tests("pre", "asymmetric", "gains_minus_losses", ["b", "se", "lo", "hi"])])
row(619, "post-2008: rho = 0.913, VIF = 6.01 (pooled 0.717, 2.06); rho of the estimates -0.92; footnote 8: -90.03 "
    "and 92.12", "replaced",
    "at lambda {:.1f}: gains {:.3f} ({:.3f}), losses {:.3f} ({:.3f}), difference {:.3f} ({:.3f}): not informative. "
    "The correlations and VIFs are dropped (" + D113 + ")",
    [tests("post", "asymmetric", "gains", ["lambda", "b", "se"]), tests("post", "asymmetric", "losses", ["b", "se"]),
     tests("post", "asymmetric", "gains_minus_losses", ["b", "se"])])

section("5.7 Account split")
row(630, "total 7.991 (s.e. 1.689); taxable 3.283 (s.e. 1.684, t = 1.95); retirement 6.288 (s.e. 1.738, t = 3.62)",
    "replaced", "taxable {:.3f} ({:.3f}) at lambda {:.1f}; retirement {:.3f} ({:.3f}) at lambda {:.1f}; both at the "
    "thesis lambda of {:.1f}: {:.3f} ({:.3f}) and {:.3f} ({:.3f}), model s.e.",
    [rep("taxable_pooled", ["b", "se_rep", "lambda"]), rep("retirement_pooled", ["b", "se_rep", "lambda"]),
     L("lambda_rule.csv", ["lambda", "b", "se"], outcome="taxable", sample="pooled", item="thesis"),
     L("lambda_rule.csv", ["b", "se"], outcome="retirement", sample="pooled", item="thesis")])
row(667, "pre-2008: taxable 5.218 (s.e. 2.174, t = 2.40); retirement 7.357 (s.e. 2.329, t = 3.16)", "replaced",
    "taxable {:.3f} ({:.3f}) at lambda {:.1f}; retirement {:.3f} ({:.3f}) at lambda {:.1f}",
    [rep("taxable_pre", ["b", "se_rep", "lambda"]), rep("retirement_pre", ["b", "se_rep", "lambda"])])
row(667, "post-2008: taxable 3.808 (s.e. 4.783, t = 0.80); retirement 1.412 (s.e. 4.586, t = 0.31)", "replaced",
    "no coefficient is quoted: one sentence with the lambdas the data allow (within 1.92 of the best), taxable {} "
    "and retirement {}",
    [lambda_set("taxable", "post"), lambda_set("retirement", "post")],
    "no searched-lambda interval exists for these outcomes (decisions 70 and 113)")
row(667, "retirement marginal effect 1.749 (s.e. 0.553, t = 3.16) to 0.292 (s.e. 0.948, t = 0.31)", "dropped",
    "no marginal effects are computed for the account split, and the post-2008 value cannot be read (decision 70)")
row(694, '"weakening ... pervasive across both account types"; Pension Protection Act of 2006', "dropped", WHY)

section("5.8 Step function and weighting forms")
row((701, 710), "pooled thirds 0.46, 1.88, 3.36; S = 2, 3, 4; "
    '"three to seven times"', "replaced",
    "{:.3f}, {:.3f}, {:.3f}; most recent over earliest: {:.1f} (halves), {:.1f} (thirds), {:.1f} (quarters)",
    [*[tests("pooled", "thirds", f"segment{i}", "b", "step_function") for i in (1, 2, 3)], segment_ratios("pooled")])
row((708, 710), "equal weights rejected: chi2 = 11.1 to 17.9, p < 0.001", "replaced",
    "F = {:.2f}, {:.2f}, {:.2f} (halves, thirds, quarters); p = {:.4f}, {:.4f}, {:.4f}",
    [*[tests("pooled", s, "all_equal", "stat", "step_function") for s in ("halves", "thirds", "quarters")],
     *[tests("pooled", s, "all_equal", "p", "step_function") for s in ("halves", "thirds", "quarters")]],
    "D1; robust variances (decision 91)")
row(754, "pre-2008 thirds: earliest 0.08 (t = 0.15), most recent 4.01 (t = 2.36); lambda 1.2; all p < 0.05",
    "replaced", "{:.3f} (t = {:.2f}) and {:.3f} (t = {:.2f}); p = {:.4f}, {:.4f}, {:.4f}",
    [tests("pre", "thirds", "segment1", ["b", "stat"], "step_function"),
     tests("pre", "thirds", "segment3", ["b", "stat"], "step_function"),
     *[tests("pre", s, "all_equal", "p", "step_function") for s in ("halves", "thirds", "quarters")]])
row(756, "post-2008 thirds 0.38, -1.03, -0.26 (chi2 = 2.25, p = 0.32); halves 6.40 against 2.23, p = 0.007; S = 3, 4",
    "replaced", "{:.3f}, {:.3f}, {:.3f} (F = {:.2f}, p = {:.3f}); halves {:.3f} against {:.3f}, p = {:.3f}; "
    "quarters p = {:.3f}",
    [*[tests("post", "thirds", f"segment{i}", "b", "step_function") for i in (1, 2, 3)],
     tests("post", "thirds", "all_equal", ["stat", "p"], "step_function"),
     tests("post", "halves", "segment2", "b", "step_function"), tests("post", "halves", "segment1", "b", "step_function"),
     tests("post", "halves", "all_equal", "p", "step_function"), tests("post", "quarters", "all_equal", "p", "step_function")])
row(758, '"collapse of monotonicity ... independently corroborates the structural break"; lambda about 1.2; '
    "three- to seven-fold", "dropped", "too strong for the corrected numbers (`docs/phase1_results.md`, Step 1.1)")
row((766, 769), "41-point grids over [0, 2] for the exponential and hyperbolic forms", "config",
    "exponential {} to {:.1f} in steps of {} ({} points); hyperbolic {} to {:.0f} in steps of {} ({} points)",
    [D("`config/config.do`: exp_*, hyp_*",
       lambda: [x for f in ("exp", "hyp") for x in (CFG[f + "_min"], CFG[f + "_min"] + CFG[f + "_step"] * (CFG[f + "_n"] - 1),
                                                    CFG[f + "_step"], CFG[f + "_n"])])])
row((803, 817), '"within 0.04 and 0.06 per cent", "under 0.01 per cent"; "statistically indistinguishable"',
    "replaced", "gap to the power form in log points (mean of five implicates): exponential {:.1f} pooled, {:.1f} "
    "before, {:.1f} after 2008; hyperbolic {:.1f}, {:.1f}, {:.1f}. The power form is preferred pooled and before "
    "2008; after 2008 the three cannot be told apart",
    [form_gaps()], "a share of the log-likelihood level has no meaning (plan Step 1.2)")

section("5.10 Bootstrap")
row(823, "200 replications", "replaced", "{:,.0f} draws, households drawn within each wave (decision 27)",
    boot("pooled", "draws"))
row(825, "five-implicate optimum about 1.2 pooled (1.0 on implicate 1); 1.2 before 2008 under either rule",
    "replaced", "pooled {:.1f} ({:.1f} on implicate 1); before 2008 {:.1f} ({:.1f})",
    [chosen("participation", "pooled"), chosen("participation", "pooled", rule="imp1"),
     chosen("participation", "pre"), chosen("participation", "pre", rule="imp1")])
row(863, "lambda 1.24 ± 0.27 and 1.41 ± 0.34; 95% intervals [1.0, 1.9] and [1.0, 2.2]", "replaced",
    "median {:.1f} ({:.1f} to {:.1f}) pooled; {:.1f} ({:.1f} to {:.1f}) before 2008",
    [*boot("pooled", "lam_sum5_p50", "lam_sum5_p2.5", "lam_sum5_p97.5"),
     *boot("pre", "lam_sum5_p50", "lam_sum5_p2.5", "lam_sum5_p97.5")])
row(863, 'bootstrap s.d. of beta 1.74 and 2.22 against 1.69 and 2.20 ("within three per cent")', "replaced",
    "{:.3f} and {:.3f} at the fixed lambda, against replicate standard errors of {:.3f} and {:.3f}",
    [*boot("pooled", "beta_full_sd"), *boot("pre", "beta_full_sd"), rep("participation_pooled", "se_rep"),
     rep("participation_pre", "se_rep")])
use(865, "of 200 draws: 68 at lambda = 0, 17 in (0, 1], 102 in [2, 3] (mean 2.50, s.d. 0.26), 13 in (1, 2) or "
    "(3, 5], 2 between the peaks; 42 per cent, 34.0 per cent, 51 per cent, 7 per cent", LAMBDA_POST)
row(867, '"post-crisis lambda differs sharply from pre-crisis 1.2 at either candidate optimum"; "not an artefact"',
    "dropped", "not supported on the corrected data: after 2008 lambda is not pinned down (decision 69)")
row(869, "rolling-window estimate for 2013-2019 (2.1); 2010", "dropped", T5)
use(871, "95% interval -5.70 to 8.83", CI_POST)
row(871, "after minus before 2008 (not in the thesis)", "replaced",
    "{:.2f} to {:.2f} at one common lambda ({:.1%} of draws below zero); {:.2f} to {:.2f} with each period's own "
    "lambda ({:.1%})",
    boot("post_minus_pre", "beta_common_p2.5", "beta_common_p97.5", "beta_common_share_below_0", "beta_chosen_p2.5",
         "beta_chosen_p97.5", "beta_chosen_share_below_0"))

section("6. Discussion")
use(883, "lambda 1.0; coefficient 7.991", BETA_POOLED)
use(883, 'marginal effect 1.830; 10th to 90th percentile about 4.4 pp; "roughly 8 pp"', AME, D113)
row(883, "approximately 1.3 (Malmendier and Nagel)", "cite")
row(885, "DC/IRA share coefficient 0.369; 401(k); late 1990s; Pension Protection Act of 2006; 1960-2007", "dropped",
    "the control is dropped (decision 74); the passage on why the risky-share result fails goes with it")
row(885, '"non-replication" of risk tolerance', "replaced", "rewritten: it replicates, {:.3f} ({:.3f})",
    [rep("risk_tolerance_pooled", ["b", "se_rep"])])
row(892, "lambda 1.2 before; peaks near 0 and about 2.5 after 2008", "replaced",
    "{:.1f} before; after 2008, within 1.92 of the best: {}",
    [chosen("participation", "pre"), lambda_set("participation", "post")])
row(898, "LR statistics 127.6 to 162.0; 1998; internet penetration 18 per cent (1997) to 62 per cent (2007); "
    "mid-1990s; 2006; Form 477", "dropped", T4 + "; " + WHY)
row(900, "lambda 2.1 after the 2013 cut, and its explanation; 2010s; late 1990s", "dropped",
    T4 + "; plan Step 1.8 deletes the explanation")
use(907, "8.06 against 7.87, Wald p = 0.876", GAINS)
row(907, "loss-aversion parameter of about 2.25 (Tversky and Kahneman)", "cite",
    note="prospect-theory framing goes (plan Step 1.8)")
use(914, "retirement 6.29 against taxable 3.28", ACCOUNT)
row(914, "base rates 49.9 against 24.5 per cent", "replaced", "{:.1%} against {:.1%}",
    [L("bridge_table.csv", "b", profile="vintage", outcome=f"mean_{o}_participation", sample="pooled")
     for o in ("retirement", "taxable")])
row(916, "internet interaction -0.132 (t = -0.08); footnote 9: 9.6 per cent (1998), 48.6 per cent (2019), -1.88 "
    "(t = -0.74), 1.64 (t = 0.58), t = 4.00; 2006", "dropped",
    "not re-estimated on the corrected data; dropped with the passages on why the effect changed (" + D113 + ")")
row(918, "rolling-window paragraph (1990s and 2000s; rebound in 2013-2019; wealth quartiles)", "dropped", T5)
row(925, "limitations: waves of 1960-1983; sample begins in 1989", "cite")
use(925, "implicate optima within [1.0, 1.3], 1.0 on implicate 1, about 1.2 on average", IMPLICATES)
row(925, "rho of the estimates -0.92; peaks at lambda = 0 and about 2.5", "dropped",
    D113 + "; the post-2008 likelihood has three regions, not two peaks (decision 69)")
row(925, "clustered standard error ratio about 1.09", "replaced", "{:.2f}",
    [D("`replicate_se.csv` [participation_pooled]: se_cluster / se_model",
       lambda: rep("participation_pooled", "se_cluster").values()[0] / rep("participation_pooled", "se_model").values()[0])])

section("7. Conclusion")
use(934, "beta = 7.99, t = 4.73; lambda 1.0", BETA_POOLED)
row(934, "approximately 1.3 (Malmendier and Nagel)", "cite")
use(936, "lambda 1.2 before 2008", LAMBDA_PRE)
use(936, "2.5 in 51 per cent of resamples, 0 in 42 per cent", LAMBDA_POST)
use(936, "bootstrap interval -5.70 to 8.83", CI_POST)
row(936, "placebo sentence", "dropped", T4)
use(938, "gains 8.06, losses 7.87, Wald p = 0.876", GAINS)
row(938, "jointly significant, p < 0.0001", "replaced", "p = {:.4f}",
    [tests("pooled", "asymmetric", "joint_zero", "p")])
use(940, "retirement 6.29 against taxable 3.28", ACCOUNT)
row(942, '"the 2022 SCF wave would ... test whether the 2020 COVID-19 crash ..."', "text",
    "corrected: 2020 is a positive year in annual data; 2022 is the down year and enters only the 2025 wave "
    "(plan Step 1.8)")

# ---- exhibits ---------------------------------------------------------------------------------------------

TABLE_ROWS = [
    ("1", "Summary statistics", (137, 169), "kept, on the corrected data",
     "to add: a new summary file from the build (Stata, with its Python twin). Pooled participation rates and mean "
     "income are already in `bridge_table.csv` [profile=vintage]"),
    ("2", "Experienced returns and risk taking (three outcomes)", (281, 324),
     "kept; risk tolerance stays in it (decision 112); a column for the risky share of all households is added",
     "`replicate_se.csv` [participation_pooled, risky_share_pooled, share_all_pooled, risk_tolerance_pooled]: b, "
     "se_rep, lambda, n_imp1; thesis-control rows from `risky_share.csv`. Of the controls only the pension control "
     "is shown, from `pension_control.csv` (decision 113)"),
    ("3", "Before and after 2008", (346, 382),
     "kept and widened: each period at its own lambda and at the common one, the set of lambdas the data allow, "
     "and the interval with lambda searched next to every post-2008 number",
     "`replicate_se.csv` [participation_pre, participation_post, participation_pre_common, "
     "participation_post_common]; `bootstrap.csv`; `lambda_profile.csv`; pension control from "
     "`pension_control.csv`"),
    ("4", "Placebo break dates", (429, 450), "dropped (decision 112)", ""),
    ("5", "Lambda across subsamples", (466, 518), "dropped (decision 112)", ""),
    ("6", "Gains and losses, pooled", (580, 617),
     "kept; the difference with its interval, and the pre-2008 column, are added",
     "`tests_rubin.csv` [table=gains_losses]"),
    ("7", "Account type, pooled", (633, 665), "kept, merged with Table 8: pooled and pre-2008 columns (decision 113)",
     "`replicate_se.csv` [taxable_pooled, taxable_pre, retirement_pooled, retirement_pre]; common-lambda rows from "
     "`lambda_rule.csv` [item=thesis]"),
    ("8", "Account type before and after 2008", (670, 692),
     "pre-2008 columns go into Table 7; post-2008 is one sentence with the lambda sets (decisions 70 and 113)",
     "`lambda_profile.csv` [taxable, retirement; post]"),
    ("9", "Step function", (716, 752), "kept; tests combined over five implicates",
     "`tests_rubin.csv` [table=step_function]"),
    ("10", "Weighting forms", (774, 801), "kept; gaps in log points on normalised weights",
     "`likelihoods.csv` [table=forms]; `lambda_choice.csv` [form=exp, hyp]"),
    ("11", "Bootstrap", (830, 861), "replaced by the 1,000-draw bootstrap, with the after-minus-before rows",
     "`bootstrap.csv`; group counts from `bootstrap_draws.csv`"),
]

FIGURE_ROWS = [
    ("1", "Participation and experienced returns, old minus young, by wave", (173, 180), "redrawn by code",
     "to add: from `data/derived/scf_households.dta` and `experience_lookup.dta`; its correlation goes to "
     "`paper/numbers.tex`. Drawn at the pooled chosen lambda (decision 113)"),
    ("2", "Mean experienced return over time", (184, 191), "redrawn by code", "as Figure 1"),
    ("3", "Participation: log-likelihood by lambda", (251, 258),
     "redrawn: mean of five implicates, normalised weights, grid from -1",
     "`lambda_profile.csv` [power, participation, pooled]"),
    ("4", "Coefficient by lambda, three outcomes", (264, 271), "redrawn, five-implicate mean",
     "`lambda_profile.csv`: beta_mean5 [participation, risky_share, risk_tolerance]"),
    ("5", "Log-likelihood by lambda, before and after 2008 (standardised)", (392, 399),
     "redrawn on the raw scale: log points below each period's best, with the 1.92 line (plan Step 2.6)",
     "`lambda_profile.csv` [power, participation, pre and post]"),
    ("6", "Coefficient by lambda, before and after 2008", (401, 408), "redrawn",
     "`lambda_profile.csv`: beta_mean5 [participation, pre and post]"),
    ("7", "Old-minus-young scatter, before and after 2008", (412, 419), "redrawn by code",
     "as Figure 1; the same lambda in both panels (decision 113)"),
    ("8", "Lambda by rolling three-wave window", (524, 536), "dropped (decision 112)", ""),
    ("A1", "Risky share: R2 by lambda", (1095, 1102), "redrawn as a log-likelihood (R2 is not stored)",
     "`lambda_profile.csv` [power, risky_share, pooled]"),
    ("A2", "Risk tolerance: log-likelihood by lambda", (1104, 1111), "redrawn",
     "`lambda_profile.csv` [power, risk_tolerance, pooled]"),
]

NEW_ROWS = [
    ("Appendix: what changed since the thesis", "`bridge_table.csv` (panels A to D of `bridge_table.md`); the change "
     "of pension control from `pension_control.csv`; the change of standard errors from `replicate_se.csv`"),
    ("Age profiles before and after 2008 (Step 2.1)", "`age_profiles.csv`"),
    ("Strength at a fixed lambda and the standardised effect (Step 2.2)", "`strength.csv`"),
    ("Pension control: holding, eligibility, offer, none (Step 1.5)", "`pension_control.csv`"),
    ("Standard errors: model, clustered, replicate-weight (Step 1.4)", "`replicate_se.csv`"),
    ("Probit scale, appendix (Step 1.7)", "`probit_scale.csv`"),
]

CHOICES = [
    "**Pooled marginal effect** (1.83 and 8.1 pp in the thesis). The pre-2008 marginal effect and standardised "
    "effect are quoted instead: the headline is that the pre-2008 effect replicates. No pooled row is estimated.",
    "**Control rows of Tables 2, 3, 6 and 7.** The main tables show the experience coefficient, the pension "
    "control and \"controls: yes\"; the control coefficients before and after 2008 are in the probit-scale "
    "appendix table.",
    "**Pseudo R2.** Not reported, in text or tables; the tables report N.",
    "**Lambda of Figures 1, 2 and 7.** The pooled chosen lambda, read from `lambda_choice.csv`; the same lambda "
    "in both panels of Figure 7.",
    "**Tables 7 and 8.** One account-split table with pooled and pre-2008 columns only. After 2008: one sentence "
    "with the lambda sets, and no coefficient, since no searched-lambda interval exists for these outcomes.",
    "**Internet interaction** (Section 6.4 and footnote 9). Dropped with the passages on why the effect changed; "
    "it belongs to the mechanisms work.",
    "**Correlation and VIF of gains and losses.** Dropped; the post-2008 row of `tests_rubin.csv` shows that the "
    "split is not informative.",
]

# ---- rendering --------------------------------------------------------------------------------------------

KIND_TEXT = {"replaced": "", "config": "", "add": "**to add:** ", "dropped": "**dropped.** ",
             "cite": "citation, unchanged", "text": "", }


def lines_text(lines):
    return f"{lines[0]}-{lines[1]}" if isinstance(lines, tuple) else str(lines)


def render_row(r):
    lines, thesis, kind, template, looks, note = r
    values, sources = [], []
    for look in looks:
        values += look.values()
        if look.source() not in sources:
            sources.append(look.source())
    now = KIND_TEXT[kind] + (template.format(*values) if template else "")
    source = "; ".join(s for s in sources if s not in ("ratio", "waves"))
    if kind == "cite":
        source = "`paper/numbers_literature.tex`, checked against the source"
    if note:
        source = f"{source}. {note}" if source else note
    cell = lambda s: str(s).replace("|", "\\|")  # noqa: E731
    return f"| {lines_text(lines)} | {cell(thesis)} | {cell(now)} | {cell(source)} |"


def exhibit_table(rows, label):
    out = [f"| {label} | Title (short) | Lines | Version 1 | Source |", "| --- | --- | --- | --- | --- |"]
    out += [f"| {n} | {t} | {lines_text(l)} | {v} | {s} |" for n, t, l, v, s in rows]
    return out


def render():
    counts = {}
    for r in ROWS:
        if not isinstance(r, str):
            counts[r[2]] = counts.get(r[2], 0) + 1
    out = [
        "# Exhibit map: from the thesis to writing-sample version 1",
        "",
        "Step A1 of decision 112. One row for every table, figure and in-text number of the thesis",
        "(`paper/Initial Latex/main (6).tex`; \"Lines\" are its line numbers): the file and row of `output/tables`",
        "that replaces it, \"dropped\", or \"to add\" where no source exists yet.",
        "",
        "This file is written by `python code/03_output/exhibit_map.py`. No number in a \"Version 1\" column is",
        "typed: each is looked up in `output/tables` or `config/config.do` when the script runs. Standard errors",
        "are the replicate-weight ones unless a row says \"model\". Step A2 turns the same look-ups into",
        "`paper/numbers.tex` and the LaTeX tables.",
        "",
        f"In-text rows: {counts.get('replaced', 0)} replaced from `output/tables`, {counts.get('config', 0)} from "
        f"`config/config.do`, {counts.get('add', 0)} to add, "
        f"{counts.get('dropped', 0)} dropped, {counts.get('cite', 0)} citations, {counts.get('text', 0)} wording only.",
        "",
        "## Choices made by H. Chen, 5 December 2026 (decision 113)",
        "",
    ]
    out += [f"{i}. {c}" for i, c in enumerate(CHOICES, 1)]
    out += ["", "## What step A2 has to add (no regression among them)", "",
            "- Thesis Table 1 on the corrected data, with participation rates by wave.",
            "- The series behind Figures 1, 2 and 7, and their three correlations.",
            "- The real return of 2008, from the return series.",
            "- Everything else in the map already has its source in `output/tables`.",
            "", "## Tables", ""]
    out += exhibit_table(TABLE_ROWS, "Thesis table")
    out += ["", "## Figures", ""]
    out += exhibit_table(FIGURE_ROWS, "Thesis figure")
    out += ["", "## New in version 1 (not in the thesis)", "", "| Exhibit | Source |", "| --- | --- |"]
    out += [f"| {t} | {s} |" for t, s in NEW_ROWS]
    out += ["", "## In-text numbers"]
    for r in ROWS:
        if isinstance(r, str):
            out += ["", f"### {r}", "", "| Line | Thesis | Version 1 | Source |", "| --- | --- | --- | --- |"]
        else:
            out.append(render_row(r))
    OUT.write_text("\n".join(out) + "\n", encoding="utf-8", newline="\n")
    print(f"{OUT.relative_to(ROOT)}: {sum(counts.values())} in-text rows, {counts}")


# ---- check: every number of the thesis text is on some row ------------------------------------------------

NUMBER = re.compile(r"(?<![\w.])-?\d[\d,]*(?:\.\d+)?")


def plain(text):
    text = re.sub(r"\\(?:ref|label|citet|citep|cite)\*?(?:\[[^\]]*\])*\{[^}]*\}", " ", text)
    text = text.replace("{,}", ",").replace("$-$", "-").replace("--", "-").replace("\\$", "$").replace("~", " ")
    return re.sub(r"[${}\\]", "", text)


LABELS = re.compile(r"(?:footnote|Figure|Table|Step|Section|decision) \d+")
# Not numbers of ours: significance levels, the 95% of an interval, percentile labels, S&P 500, 401(k), COVID-19
IGNORE = {"0.01", "0.05", "0.10", "95", "10", "90", "500", "401", "19"}


def numbers(text):
    """Numeric tokens of a text, without labels, calendar years, single digits and the conventional ones."""
    found = {m.group().rstrip(",").replace(",", "") for m in NUMBER.finditer(LABELS.sub(" ", text))}
    year = lambda t: t.isdigit() and len(t) == 4 and 1871 <= int(t) <= 2026  # noqa: E731
    return {t for t in found if not (t.lstrip("-") in IGNORE or year(t.lstrip("-")) or len(t.lstrip("-")) == 1)}


def check():
    tex = THESIS.read_text(encoding="utf-8").splitlines()
    blocks = [l for _, _, l, _, _ in TABLE_ROWS + FIGURE_ROWS]
    in_block = lambda i: any(a <= i <= b for a, b in blocks)  # noqa: E731
    span = lambda l: range(l[0], l[1] + 1) if isinstance(l, tuple) else range(l, l + 1)  # noqa: E731
    covered, problems = {}, []
    for r in ROWS:
        if isinstance(r, str):
            continue
        text = " ".join(plain(tex[i - 1]) for i in span(r[0]))
        found = numbers(text)
        for token in numbers(plain(r[1])):
            bare = token.lstrip("-")
            if token not in found and bare not in found:
                problems.append(f"row at {lines_text(r[0])}: {token} is not on that line of the thesis")
            for i in span(r[0]):
                covered.setdefault(i, set()).update({token, bare})
    first = next(i for i, l in enumerate(tex, 1) if "\\begin{abstract}" in l)
    last = next(i for i, l in enumerate(tex, 1) if "\\begin{thebibliography}" in l)
    for i in range(first, last):
        if in_block(i) or tex[i - 1].lstrip().startswith("%"):
            continue
        if any(a <= i <= b for a, b in ((426, 456), (463, 568))):      # the two dropped subsections
            continue
        missing = {t for t in numbers(plain(tex[i - 1])) if t.lstrip("-") not in covered.get(i, set())}
        if missing:
            problems.append(f"line {i}: no row for {sorted(missing)}")
    print("\n".join(problems) if problems else "check: every number of the thesis text is on a row")
    return not problems


if __name__ == "__main__":
    render()
    if len(sys.argv) > 1 and sys.argv[1] == "check":
        sys.exit(0 if check() else 1)
