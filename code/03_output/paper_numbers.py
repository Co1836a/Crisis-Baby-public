"""Every number the paper quotes in its text, as LaTeX macros: paper/numbers.tex.

    python code/03_output/paper_numbers.py

One \\newcommand per number, each read from output/tables or config/config.do through the look-ups of
lookup.py (a look-up that does not match exactly one row stops the script). The comment after each macro names
its source. The paper never types a number of ours: it writes \\betaPooled, not 7.735.

Formats: three decimals for coefficients and standard errors, two for interval ends and t statistics, one for
lambda. Macros ending in Pct or Pts are multiplied by 100 (per cent, percentage points); the text adds the
sign or the word. A minus sign is set in math mode, so the macros work in text and in formulas. Standard
errors are the replicate-weight ones unless the name says Model or Cluster.

Macros that start with thesis are numbers as the thesis printed them (config/thesis_targets.csv), for the
appendix on what changed.
"""
import math
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(Path(__file__).resolve().parent))

import pandas as pd  # noqa: E402

from lookup import (CFG, CUTOFF, D, L, boot, chosen, draw_groups, form_gaps, implicate_optima,  # noqa: E402
                    lambda_set, rep, segment_ratios, strength, summary, tests, thesis, tstat, wave_rates)

OUT = ROOT / "paper" / "numbers.tex"
MACROS = []          # (name, text, source)


def tex_number(value, fmt):
    """A number as LaTeX text: thousands separated by {,}, the minus sign in math mode."""
    if isinstance(value, str):
        return value.replace("-", "\\ensuremath{-}")
    text = format(abs(value), fmt)
    negative = value < 0 and float(text.replace(",", "")) != 0
    return ("\\ensuremath{-}" if negative else "") + text.replace(",", "{,}")


def add(name, fmt, look, index=0):
    """Macro `name` = value number `index` of a look-up, in format `fmt` ("s" for text)."""
    if not name.isalpha():
        raise ValueError(f"{name}: a LaTeX macro name has letters only")
    if any(name == m[0] for m in MACROS):
        raise ValueError(f"{name} is defined twice")
    value = look.values()[index]
    MACROS.append((name, tex_number(value, fmt), look.source().replace("`", "")))


def pair(name, look, fmt=".3f"):
    """Coefficient and standard error: beta<name> and se<name>."""
    add("beta" + name, fmt, look, 0)
    add("se" + name, fmt, look, 1)


def est(name, look, fmt=".3f"):
    """An estimate that is not an experience coefficient, and its standard error: <name> and se<Name>."""
    add(name, fmt, look, 0)
    add("se" + name[0].upper() + name[1:], fmt, look, 1)


def cfg(name, key, fmt="d"):
    add(name, fmt, D(f"config/config.do: {key}", lambda: CFG[key]))


SAMPLES = (("Pooled", "pooled"), ("Pre", "pre"), ("Post", "post"))

# ---- sample and grid --------------------------------------------------------------------------------------
add("nWaves", "d", D("config/config.do: waves", lambda: len(CFG["waves"])))
add("firstWave", "d", D("config/config.do: waves", lambda: CFG["waves"][0]))
add("lastWave", "d", D("config/config.do: waves", lambda: CFG["waves"][-1]))
add("lastPreWave", "d", D("config/config.do: waves, post_start",
                          lambda: max(w for w in CFG["waves"] if w < CFG["post_start"])))
cfg("postStart", "post_start")
cfg("ageMin", "age_min")
cfg("ageMax", "age_max")
cfg("lamMin", "lambda_min")
cfg("lamStep", "lambda_step", ".1f")
cfg("lamPoints", "lambda_n")
add("lamMax", ".0f", D("config/config.do: lambda_min, lambda_step, lambda_n",
                       lambda: CFG["lambda_min"] + CFG["lambda_step"] * (CFG["lambda_n"] - 1)))
for tag, sample in SAMPLES:
    add("n" + tag, ",.0f", rep(f"participation_{sample}", "n_imp1"))
add("nParticipants", ",.0f", rep("risky_share_pooled", "n_imp1"))
add("nParameters", ".0f", L("likelihoods.csv", "k", table="forms", sample="pooled", form="power"))

# ---- participation: coefficient, lambda, intervals --------------------------------------------------------
for tag, sample in SAMPLES:
    spec = rep(f"participation_{sample}", ["b", "se_rep", "lo_rep", "hi_rep", "se_model", "se_cluster"])
    pair(tag, spec)
    add("t" + tag, ".2f", tstat(spec))
    add("ciLo" + tag, ".2f", spec, 2)
    add("ciHi" + tag, ".2f", spec, 3)
    add("seModel" + tag, ".3f", spec, 4)
    add("seCluster" + tag, ".3f", spec, 5)
    add("lam" + tag, ".1f", chosen("participation", sample))
    add("lamImpOne" + tag, ".1f", chosen("participation", sample, rule="imp1"))
    add("lamSet" + tag, "s", lambda_set("participation", sample))
    # bootstrap with the lambda search redone in every draw
    for name, stat, fmt in (("bootLo", "beta_chosen_p2.5", ".2f"), ("bootHi", "beta_chosen_p97.5", ".2f"),
                            ("bootSd", "beta_chosen_sd", ".3f"), ("bootFixedLo", "beta_full_p2.5", ".2f"),
                            ("bootFixedHi", "beta_full_p97.5", ".2f"), ("bootFixedSd", "beta_full_sd", ".3f"),
                            ("bootLamLo", "lam_sum5_p2.5", ".1f"), ("bootLamMed", "lam_sum5_p50", ".1f"),
                            ("bootLamHi", "lam_sum5_p97.5", ".2f" if sample == "post" else ".1f")):
        add(name + tag, fmt, boot(sample, stat)[0])
    add("bootNegLamPct" + tag, ".1f", boot(sample, "share_lambda_below_0", scale=100)[0])
    add("bootEdgePct" + tag, ".1f", boot(sample, "share_at_edge", scale=100)[0])
add("clusterRatio", ".2f", D("replicate_se.csv [participation_pooled]: se_cluster / se_model",
                             lambda: rep("participation_pooled", "se_cluster").values()[0]
                             / rep("participation_pooled", "se_model").values()[0]))
add("bootDraws", ",.0f", boot("pooled", "draws")[0])
groups = draw_groups()
for i, name in enumerate(("bootPostDraws", "bootPostBelowZero", "bootPostZeroToOne", "bootPostAboveOne",
                          "bootPostAtZero")):
    add(name, ",.0f", groups, i)
add("bootPostLowerEdgePct", ".1f", D(groups.source(), lambda: 100 * groups.values()[5]))
add("lamImplicatesLo", ".1f", implicate_optima("participation", "pooled"), 0)
add("lamImplicatesHi", ".1f", implicate_optima("participation", "pooled"), 1)
pair("PostAtZero", L("lambda_rule.csv", ["b", "se"], outcome="participation", sample="post", item="thesis"))

# both periods at the pooled lambda, and the change after 2008
for tag, sample in SAMPLES[1:]:
    pair(tag + "Common", rep(f"participation_{sample}_common", ["b", "se_rep"]))
for tag, stem in (("Common", "beta_common"), ("Own", "beta_chosen")):
    looks = boot("post_minus_pre", f"{stem}_p2.5", f"{stem}_p97.5")
    add("bootChangeLo" + tag, ".2f", looks[0])
    add("bootChangeHi" + tag, ".2f", looks[1])
    add("bootChangeBelowZeroPct" + tag, ".1f", boot("post_minus_pre", f"{stem}_share_below_0", scale=100)[0])

# ---- marginal effects and the standardised effect (Step 2.2) ----------------------------------------------
for tag, s in SAMPLES[1:]:
    est("ame" + tag, strength("own", f"ame_{s}", ["est", "se_rep"]))
    add("spreadPts" + tag, ".1f", strength("own", f"spread_{s}", scale=100))
    add("spreadWithinPts" + tag, ".1f", strength("own", f"spread_w_{s}", scale=100))
    est("effectPts" + tag, strength("own", f"delta_{s}", ["est", "se_rep"], scale=100), ".1f")
    est("effectWithinPts" + tag, strength("own", f"delta_w_{s}", ["est", "se_rep"], scale=100), ".1f")
    for end, q in (("Lo", "p2.5"), ("Hi", "p97.5")):
        add(f"bootEffect{end}Pts{tag}", ".1f", strength("search", f"delta_{s}_{q}", scale=100, panel="bootstrap"))
        add(f"bootEffectWithin{end}Pts{tag}", ".1f",
            strength("search", f"delta_w_{s}_{q}", scale=100, panel="bootstrap"))
for tag, stem in (("", "delta"), ("Within", "delta_w")):
    change = strength("own", f"{stem}_diff", ["est", "se_rep", "p_rep"])
    est(f"effect{tag}ChangePts", D(change.source(), lambda c=change: [100 * x for x in c.values()[:2]]), ".1f")
    add(f"pEffect{tag}Change", ".3f", change, 2)
    add(f"bootEffect{tag}ChangeLoPts", ".1f", strength("search", f"{stem}_diff_p2.5", scale=100, panel="bootstrap"))
    add(f"bootEffect{tag}ChangeHiPts", ".1f", strength("search", f"{stem}_diff_p97.5", scale=100, panel="bootstrap"))
    add(f"bootEffect{tag}SmallerPct", ".1f",
        strength("search", f"{stem}_diff_share_below_0", scale=100, panel="bootstrap"))

# ---- age profiles (Step 2.1): slopes at each period's own lambda ------------------------------------------
for tag, model in (("CommonProfile", "common"), ("TiltProfile", "tilt"), ("PeriodProfile", "period")):
    for part, stat in (("Pre", "b_pre"), ("Post", "b_post"), ("Change", "diff")):
        look = L("age_profiles.csv", ["est", "se_rep", "p_rep"], model=model, lambdas="periods", stat=stat)
        pair(part + tag, look)
        if stat == "diff":
            add("pChange" + tag, ".3f", look, 2)
est("tilt", L("age_profiles.csv", ["est", "se"], model="tilt", lambdas="periods", stat="tilt"), ".4f")
slopes = D("age_profiles.csv [stat=b_pre]: smallest and largest pre-2008 slope over all rows",
           lambda: [f(L("age_profiles.csv", "est", model=m, lambdas=k, stat="b_pre").values()[0]
                      for m in ("common", "tilt", "period", "split") for k in ("common", "periods", "own"))
                    for f in (min, max)])
add("betaPreLowest", ".1f", slopes, 0)
add("betaPreHighest", ".1f", slopes, 1)
# equal slopes at fixed lambdas (Step 2.2): the range of p-values with period-specific profiles, and the
# one rejection (common profile, lambda 0)
p_values = D("strength.csv [panel=fixed, model=period, stat=diff]: smallest and largest p_rep",
             lambda: [f(L("strength.csv", "p_rep", panel="fixed", model="period", item=i, stat="diff").values()[0]
                        for i in ("pooled", "fixed1", "fixed2", "fixed3")) for f in (min, max)])
add("pEqualSlopesLowest", ".3f", p_values, 0)
add("pEqualSlopesHighest", ".3f", p_values, 1)
zero = L("strength.csv", ["est", "se_rep", "p_rep", "lambda"], panel="fixed", model="common", item="fixed1", stat="diff")
pair("ChangeCommonProfileAtZero", zero)
add("pChangeCommonProfileAtZero", ".3f", zero, 2)

# ---- the other outcomes -----------------------------------------------------------------------------------
for tag, spec in (("Share", "risky_share_pooled"), ("ShareAll", "share_all_pooled"), ("Risk", "risk_tolerance_pooled")):
    look = rep(spec, ["b", "se_rep", "lo_rep", "hi_rep", "lambda"])
    pair(tag, look)
    add("ciLo" + tag, ".2f", look, 2)
    add("ciHi" + tag, ".2f", look, 3)
    add("lam" + tag, ".1f", look, 4)
add("lamSetShare", "s", lambda_set("risky_share", "pooled"))
add("lamSetRisk", "s", lambda_set("risk_tolerance", "pooled"))
est("ameShareAll", L("risky_share.csv", ["ame", "se_ame"], outcome="share_all", spec="main", item="chosen"), ".2f")
pair("ShareThesisControls", L("risky_share.csv", ["b", "se"], outcome="risky_share", spec="thesis_controls", item="chosen"))
pair("RiskThesisControls", L("risky_share.csv", ["b", "se"], outcome="risk_tolerance", spec="thesis_controls", item="chosen"))

# account split: pooled and before 2008 only; after 2008 the lambda sets (decision 113)
for tag, outcome in (("Taxable", "taxable"), ("Retirement", "retirement")):
    for stag, sample in SAMPLES[:2]:
        look = rep(f"{outcome}_{sample}", ["b", "se_rep", "lambda"])
        pair(tag + stag, look)
        add("t" + tag + stag, ".2f", tstat(look))
        add("lam" + tag + stag, ".1f", look, 2)
    add("lamSet" + tag + "Post", "s", lambda_set(outcome, "post"))
    if outcome == "taxable":            # on all waves the taxable coefficient is not well determined (step A4)
        for end, col in (("Lo", "lo_rep"), ("Hi", "hi_rep")):
            add(f"ci{end}TaxablePooled", ".2f", rep("taxable_pooled", col))
        add("lamSetTaxablePooled", "s", lambda_set(outcome, "pooled"))
    pair(tag + "PooledThesisLam", L("lambda_rule.csv", ["b", "se"], outcome=outcome, sample="pooled", item="thesis"))

# ---- gains and losses (model standard errors: decision 91) ------------------------------------------------
for tag, sample in SAMPLES:
    pair("Gains" + tag, tests(sample, "asymmetric", "gains", ["b", "se"]))
    pair("Losses" + tag, tests(sample, "asymmetric", "losses", ["b", "se"]))
    gap = tests(sample, "asymmetric", "gains_minus_losses", ["b", "se", "lo", "hi", "p"])
    pair("GainsMinusLosses" + tag, gap)
    add("ciLoGainsMinusLosses" + tag, ".2f", gap, 2)
    add("ciHiGainsMinusLosses" + tag, ".2f", gap, 3)
    add("pGainsMinusLosses" + tag, ".3f", gap, 4)
joint = tests("pooled", "asymmetric", "joint_zero", ["stat", "df1", "df2", "p"])
add("fGainsLossesZero", ".2f", joint, 0)
add("dfGainsLossesZero", ".0f", joint, 2)
add("pGainsLossesZero", ".4f", joint, 3)
add("lamGainsLosses", ".1f", tests("pooled", "asymmetric", "gains", "lambda"))

# ---- step function ----------------------------------------------------------------------------------------
PIECES = (("Halves", "halves", 2), ("Thirds", "thirds", 3), ("Quarters", "quarters", 4))
ORDINAL = ("One", "Two", "Three", "Four")
for tag, sample in SAMPLES:
    for ptag, spec, pieces in PIECES:
        test = tests(sample, spec, "all_equal", ["stat", "p"], "step_function")
        add(f"fStep{ptag}{tag}", ".2f", test, 0)
        add(f"pStep{ptag}{tag}", ".4f", test, 1)
    for i in range(3):
        add(f"betaThird{ORDINAL[i]}{tag}", ".3f", tests(sample, "thirds", f"segment{i + 1}", "b", "step_function"))
    ratios = segment_ratios(sample)
    if sample != "post":                       # after 2008 the earliest coefficient is near zero: no ratio
        for i, (ptag, _, _) in enumerate(PIECES):
            add(f"stepRatio{ptag}{tag}", ".1f", ratios, i)

# ---- weighting forms and the split statistic --------------------------------------------------------------
gaps = form_gaps()
for i, (form, (tag, _)) in enumerate((f, s) for f in ("Exp", "Hyp") for s in SAMPLES):
    add(f"gap{form}{tag}", ".1f", gaps, i)
split = L("likelihoods.csv", ["ll_mean5", "ll_imp1", "k"], table="split_lr", sample="all", form="power")
add("splitStat", ".2f", split, 0)
add("splitStatImpOne", ".2f", split, 1)
add("splitParameters", ".0f", split, 2)

# ---- pension control (Step 1.5) and probit scale (Step 1.7) -----------------------------------------------
for tag, sample in SAMPLES:
    est("eligibility" + tag, L("pension_control.csv", ["b_control", "se_control"], table="coef", spec="eligibility",
                                sample=sample, item="own_lambda"))
    for ctag, spec in (("ThesisControl", "thesis"), ("NoPlanControl", "none"), ("OfferControl", "offered")):
        pair(ctag + tag, L("pension_control.csv", ["b", "se"], table="coef", spec=spec, sample=sample, item="main_lambda"))
for year in (CFG["waves"][0], max(w for w in CFG["waves"] if w < CFG["post_start"])):
    when = "First" if year == CFG["waves"][0] else "LastPre"
    for tag, var in (("holding", "has_dc_pension"), ("eligible", "plan_eligible")):
        add(f"{tag}{when}WavePct", ".1f", L("pension_control.csv", "b", scale=100, table="share", spec=var,
                                             sample=str(year), item="mean"))
omega = L("probit_scale.csv", ["est", "se"], table="hetprobit", sample="pooled", item="common", stat="lnsigma")
est("omegaScale", omega)
add("sigmaRatio", ".2f", D(omega.source() + ", exponentiated", lambda: math.exp(omega.values()[0])))

# ---- summary statistics, figures' correlations, the crisis return (21_summary.do) --------------------------
add("lamFigures", ".1f", summary("lambda", "pooled", "experience", "lambda"))
for tag, variable, fmt in (("Age", "age", ".1f"), ("Liquid", "real_liq", ",.0f"), ("Financial", "real_fin", ",.0f"),
                           ("Income", "real_income", ",.0f"), ("RiskTolerance", "risktol", ".2f")):
    add("mean" + tag, fmt, summary("stats", "all", variable, "mean"))
    if variable.startswith("real"):
        add("median" + tag, fmt, summary("stats", "all", variable, "p50"))
for stat, word in (("mean", "Mean"), ("p10", "PTen"), ("p50", "Median"), ("p90", "PNinety")):
    add(f"share{word}", ".3f", summary("stats", "participants", "risky_share", stat))
    add(f"experience{word}Pct", ".1f", summary("stats", "all", "experience", stat, 100))
for tag, variable in (("Participation", "stock_participation"), ("Taxable", "taxable_participation"),
                      ("Retirement", "retirement_participation")):
    add(f"rate{tag}Pct", ".1f", summary("stats", "all", variable, "mean", 100))
    rates = wave_rates(variable)
    add(f"peakWave{tag}", "d", rates, 0)
    for i, name in enumerate(("Peak", "FirstWave", "FirstPostWave", "LastWave"), 1):
        add(f"rate{name}{tag}Pct", ".1f", rates, i)
for tag, sample in SAMPLES:
    look = summary("corr", sample, "old_minus_young", "corr", cols=["value", "n"])
    add("corrOldYoung" + tag, ".3f", look, 0)
    add("corrOldYoungWaves" + tag, ".0f", look, 1)
cfg("oldAbove", "old_above")
cfg("youngUpTo", "young_upto")
cfg("crisisYear", "crisis_year")
add("crisisReturnPct", ".1f", summary("returns", CFG["crisis_year"], "real_return", "value", 100))

# ---- the thesis as printed (config/thesis_targets.csv), for the appendix on what changed ------------------
for tag, sample in SAMPLES:
    add("thesisBeta" + tag, ".3f", thesis("participation", sample))
    add("thesisSe" + tag, ".3f", thesis("participation", sample, "se"))
    add("thesisLam" + tag, ".1f", thesis("participation", sample, "lambda"))
    add("thesisCorrOldYoung" + tag, ".3f", thesis("corr_old_young", sample))
add("thesisLamFigures", ".1f", thesis("corr_old_young", "pooled", "lambda"))
add("thesisBetaRisk", ".3f", thesis("risk_tolerance", "pooled"))
add("thesisBetaShare", ".3f", thesis("risky_share", "pooled"))
add("thesisMeanIncome", ",.0f", thesis("mean_real_income", "pooled"))
add("thesisRateRetirementPct", ".1f", D(thesis("mean_retirement_participation", "pooled").source(),
                                        lambda: 100 * thesis("mean_retirement_participation", "pooled").values()[0]))

# ---- added for the text of version 1 (step A3) ------------------------------------------------------------
# the abstract quotes one decimal
pair("PreShort", rep("participation_pre", ["b", "se_rep"]), ".1f")
for name, look in zip(("bootLoPostShort", "bootHiPostShort"), boot("post", "beta_chosen_p2.5", "beta_chosen_p97.5")):
    add(name, ".1f", look)
add("nPreWaves", "d", D("config/config.do: waves, post_start",
                        lambda: sum(w < CFG["post_start"] for w in CFG["waves"])))
add("nPostWaves", "d", D("config/config.do: waves, post_start",
                         lambda: sum(w >= CFG["post_start"] for w in CFG["waves"])))
WORDS = ("zero one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen "
         "seventeen eighteen nineteen twenty").split()
for name in ("nWaves", "nPreWaves", "nPostWaves"):          # the same counts as words, for running text
    count = next(text for macro, text, _ in MACROS if macro == name)
    add(name + "Word", "s", D("the same count in words", lambda c=count: WORDS[int(c)]))
add("lamCutoff", ".2f", D("code/03_output/lookup.py: CUTOFF (half the 95 per cent point of chi-squared with one "
                          "degree of freedom)", lambda: CUTOFF))
# the 10th-to-90th percentile gap of the experienced return at the pooled lambda, in both periods
for tag, s in SAMPLES[1:]:
    add("spreadCommonPts" + tag, ".1f", strength("common", f"spread_{s}", scale=100))
est("effectCommonPtsPre", strength("common", "delta_pre", ["est", "se_rep"], scale=100), ".1f")
est("effectCommonChangePts", strength("common", "delta_diff", ["est", "se_rep"], scale=100), ".1f")
# return timing: the bridge step before the change of timing (thesis timing) and the step after it (calendar
# timing), each sample at the lambda its five implicates choose; thesis controls and model standard errors
for tag, profile in (("ThesisTiming", "reteq"), ("CalendarTiming", "timing")):
    look = L("bridge_table.csv", ["b", "se", "lambda"], profile=profile, outcome="participation", sample="pre",
             rule="sum5")
    pair("Pre" + tag, look)
    add("lamPre" + tag, ".1f", look, 2)
    add("lamPost" + tag, ".1f", L("bridge_table.csv", "lambda", profile=profile, outcome="participation",
                                  sample="post", rule="sum5"))

# ---- numbers quoted from other papers (config/literature.csv), each with the place it was checked against ----
LITERATURE = []
for _, r in pd.read_csv(ROOT / "config" / "literature.csv").iterrows():
    if not r.macro.isalpha() or any(r.macro == m[0] for m in MACROS + LITERATURE):
        raise ValueError(f"literature.csv: macro name {r.macro}")
    LITERATURE.append((r.macro, tex_number(float(r.value) * float(r.scale), r.format), f"{r.source}; {r.checked}"))


# ---- wording that rests on a comparison of two numbers: stop if it no longer holds ---------------------------
def value(name, macros):
    text = next(t for m, t, _ in macros if m == name)
    return float(text.replace("\\ensuremath{-}", "-").replace("{,}", ""))


THEIR_LAMBDA = float(pd.read_csv(ROOT / "config" / "literature.csv").set_index("macro").value["mnLamRiskTolerance"])
WORDING = [("risk tolerance: 'same sign, under half the size' of Malmendier and Nagel's coefficient",
            0 < value("betaRisk", MACROS) < 0.5 * value("mnBetaRiskTolerance", LITERATURE)),
           ("risk tolerance: 'statistically significant' (95 per cent interval above zero)",
            value("ciLoRisk", MACROS) > 0),
           ("risk tolerance: 'their lambda lies inside the set my data allow'",
            any(float(a) <= THEIR_LAMBDA <= float(b) for a, b in
                (piece.split(" to ") for piece in lambda_set("risk_tolerance", "pooled").values()[0].split("; ")
                 if " to " in piece)))]
HALVES_POST = [tests("post", "halves", f"segment{i}", "b", tab="step_function").values()[0] for i in (1, 2)]
QUARTERS_POST = [tests("post", "quarters", f"segment{i}", "b", tab="step_function").values()[0] for i in (1, 2, 3, 4)]
WORDING += [("step function after 2008: 'with halves the recent half still carries the larger coefficient'",
             HALVES_POST[1] > HALVES_POST[0]),
            ("step function after 2008: 'with quarters the coefficients do not rise from the earliest to the most recent'",
             QUARTERS_POST != sorted(QUARTERS_POST)),
            ("taxable accounts, all waves: 'the whole grid' is within the cut-off",
             value("lamMin", MACROS) == float(lambda_set("taxable", "pooled").values()[0].split(" to ")[0])
             and value("lamMax", MACROS) == float(lambda_set("taxable", "pooled").values()[0].split(" to ")[-1])),
            ("standardised effect at the pooled lambda: the change 'would be significant on its own standard error'",
             abs(value("effectCommonChangePts", MACROS)) > 1.96 * value("seEffectCommonChangePts", MACROS))]
for claim, holds in WORDING:
    if not holds:
        raise ValueError(f"the text says something the numbers no longer support: {claim}")


def write_file(out, macros, head):
    width = max(len(name) + len(text) for name, text, _ in macros) + 16
    lines = head + [f"\\newcommand{{\\{name}}}{{{text}}}".ljust(width) + f"% {source}" for name, text, source in macros]
    out.parent.mkdir(exist_ok=True)
    out.write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")
    print(f"{out.relative_to(ROOT)}: {len(macros)} macros")


def write():
    write_file(OUT, MACROS,
               ["% Written by code/03_output/paper_numbers.py from output/tables and config/config.do. Do not edit by hand.",
                "% Each macro is one number of the text; the comment names its source."])
    write_file(OUT.with_name("numbers_literature.tex"), LITERATURE,
               ["% Written by code/03_output/paper_numbers.py from config/literature.csv. Do not edit by hand.",
                "% Numbers quoted from other papers; the comment names the table and what it was checked against."])


if __name__ == "__main__":
    write()
