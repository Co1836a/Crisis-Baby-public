"""Every table of the paper, as LaTeX: paper/tables/<name>.tex.

    python code/03_output/paper_tables.py            all tables
    python code/03_output/paper_tables.py main ...   only the named ones

Each file is a complete table float (caption, label, body, notes) that the paper reads with \\input; the
paper's preamble needs booktabs, threeparttable and adjustbox. Every
cell is read from output/tables through lookup.py: nothing is estimated here and no number is typed. Standard
errors are the replicate-weight ones (Step 1.4) unless the notes of a table say "model". No significance
stars: the tables give standard errors and intervals.

    summary           thesis Table 1 (needs output/tables/summary.csv: 21_summary.do)
    main              thesis Table 2: participation, risky share, risk tolerance
    periods           thesis Table 3: before and after 2008
    gains_losses      thesis Table 6
    accounts          thesis Tables 7 and 8: pooled and pre-2008 columns (decision 113)
    step_function     thesis Table 9
    forms             thesis Table 10
    bootstrap         thesis Table 11
    age_profiles      Step 2.1
    strength, standardised_effect           Step 2.2
    pension_control   Step 1.5
    standard_errors   Step 1.4
    probit_scale, controls                  Step 1.7; the control coefficients before and after 2008
    bridge, bridge_other, bridge_descriptive    appendix: from the thesis numbers to the corrected ones
"""
import math
import sys
from pathlib import Path

import pandas as pd

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(Path(__file__).resolve().parent))

from lookup import CFG, TABLES, L, form_gaps, lambda_set  # noqa: E402

OUT = ROOT / "paper" / "tables"
SAMPLES = ("pooled", "pre", "post")
PERIOD = {"pooled": "Pooled", "pre": "Before 2008", "post": "After 2008"}
MODEL_SE = "model (robust) standard errors, combined over the five implicates with Rubin's rules"


# ---- cells ------------------------------------------------------------------------------------------------

def g(name, col, **where):
    """One value of an output table (the row must be unique)."""
    return L(name, col, **where).values()[0]


def num(x, digits=3):
    if isinstance(x, float) and math.isnan(x):
        return ""
    text = f"{abs(x):,.{digits}f}".replace(",", "{,}")
    return ("$-$" if x < 0 and float(text.replace("{,}", "")) != 0 else "") + text


def par(x, digits=3):
    return f"({num(x, digits)})" if num(x, digits) else ""


def both(b, se, digits=3):
    return f"{num(b, digits)} {par(se, digits)}"


def interval(lo, hi, digits=2):
    return f"[{num(lo, digits)}, {num(hi, digits)}]"


def pv(p, digits=3):
    """A p-value; below the last digit shown it is printed as an inequality."""
    floor = 10 ** -digits
    return f"$<${floor:.{digits}f}" if p < floor else num(p, digits)


def lam_set(outcome, sample):
    return lambda_set(outcome, sample).values()[0].replace("-", "$-$")


def boot(sample, stat):
    return g("bootstrap.csv", "value", sample=sample, stat=stat)


def rep(spec, col):
    return g("replicate_se.csv", col, spec=spec)


def row(*cells):
    return " & ".join(str(c) for c in cells) + " \\\\"


def panel(title, columns):
    return f"\\multicolumn{{{columns}}}{{l}}{{\\textit{{{title}}}}} \\\\"


def sample_text():
    return (f"SCF {CFG['waves'][0]}--{CFG['waves'][-1]}, household heads aged {CFG['age_min']}--{CFG['age_max']} "
            "with positive liquid assets; SCF weights")


CONTROLS = ("Controls: age dummies, year effects, log income and its square, log liquid assets and its square "
            "interacted with year, education, race, marital status, children, retirement, self-employment, "
            "defined-benefit coverage and eligibility for an employer plan.")
REPLICATE = ("Standard errors in parentheses: the Federal Reserve's 999 replicate weights on the first implicate, "
             "plus the imputation variance across the five implicates.")
LAMBDA = ("$\\lambda$ is the grid point with the highest log-likelihood summed over the five implicates "
          f"(grid ${CFG['lambda_min']}$ to {CFG['lambda_min'] + CFG['lambda_step'] * (CFG['lambda_n'] - 1):g} in steps of "
          f"{CFG['lambda_step']}); ``within 1.92'' lists the grid points whose log-likelihood, as the mean over "
          "the five implicates, is within 1.92 of the best.")


def write(name, caption, columns, lines, notes, size="\\small", colsep=None):
    """One float: a tabular with column spec `columns` and body `lines`; `notes` is a list of paragraphs;
    `colsep` narrows the space between columns (in points) for wide tables."""
    out = ["% Written by code/03_output/paper_tables.py from output/tables. Do not edit by hand.",
           "% Needs booktabs, threeparttable and adjustbox (a table wider than the text is scaled down to fit).",
           "\\begin{table}[htbp]", "\\centering", f"\\caption{{{caption}}}\\label{{tab:{name}}}",
           "\\begin{adjustbox}{max width=\\textwidth}", "\\begin{threeparttable}", size]
    if colsep:
        out.append(f"\\setlength{{\\tabcolsep}}{{{colsep}pt}}")
    out += [f"\\begin{{tabular}}{{{columns}}}", "\\toprule", *lines, "\\bottomrule", "\\end{tabular}"]
    out += ["\\begin{tablenotes}[flushleft]\\footnotesize"]
    out += ["\\item " + ("\\textit{Notes:} " if i == 0 else "") + text for i, text in enumerate(notes)]
    out += ["\\end{tablenotes}", "\\end{threeparttable}", "\\end{adjustbox}", "\\end{table}"]
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / f"{name}.tex").write_text("\n".join(out) + "\n", encoding="utf-8", newline="\n")
    print(f"paper/tables/{name}.tex")


# ---- thesis Table 1 ---------------------------------------------------------------------------------------

def summary():
    if not (TABLES / "summary.csv").exists():
        print("paper/tables/summary.tex: not written, output/tables/summary.csv is missing (run_stata_summary.bat)")
        return
    s = lambda sample, variable, stat: g("summary.csv", "value", table="stats", sample=sample, variable=variable, stat=stat)  # noqa: E731
    n = lambda sample: g("summary.csv", "n", table="stats", sample=sample, variable="age", stat="mean")  # noqa: E731
    lam = g("summary.csv", "value", table="lambda", sample="pooled", variable="experience", stat="lambda")
    label = {"age": ("Age", 1), "real_liq": ("Liquid assets (\\$)", 0), "real_fin": ("Financial assets (\\$)", 0),
             "real_income": ("Income (\\$)", 0), "risktol": ("Risk tolerance (1--4)", 2), "risky_share": ("Risky share", 3),
             "experience": (f"Experienced return ($\\lambda = {lam:.1f}$)", 4),
             "stock_participation": ("Holds stocks", 3), "taxable_participation": ("\\quad in taxable accounts", 3),
             "retirement_participation": ("\\quad in retirement accounts", 3)}
    lines = [row("", "Mean", "SD", "p10", "p50", "p90"), "\\midrule"]
    for sample, title, variables in (
            ("all", "Panel A: All households", ["age", "real_liq", "real_fin", "real_income", "stock_participation",
                                                "taxable_participation", "retirement_participation", "risktol", "experience"]),
            ("participants", "Panel B: Stock-market participants", ["real_liq", "real_income", "risky_share", "risktol",
                                                                    "experience"])):
        lines.append(panel(f"{title} ($N = {num(n(sample), 0)}$)", 6) + "[3pt]")
        for v in variables:
            text, digits = label[v]
            if v.endswith("participation"):
                lines.append(row(text, num(s(sample, v, "mean"), digits), "", "", "", ""))
            else:
                lines.append(row(text, *[num(s(sample, v, stat), digits) for stat in ("mean", "sd", "p10", "p50", "p90")]))
        if sample == "all":
            lines.append("\\midrule")
    write("summary", "Summary statistics", "lccccc", lines,
          [f"{sample_text()}. Each statistic is computed on each implicate and averaged over the five; $N$ is the "
           f"number of households in the first implicate. Dollar amounts are in the dollars of the Federal Reserve's "
           f"extract ({CFG['extract_vintage'][-7:-3]}); income and liquid assets are winsorised at the 1st and 99th "
           "percentiles within each wave. Risk tolerance runs from 1 (no financial risk) to 4 (substantial risk). "
           "The experienced return is taken at the $\\lambda$ of the pooled participation probit."])


# ---- thesis Table 2 ---------------------------------------------------------------------------------------

def main():
    specs = ["participation_pooled", "risky_share_pooled", "share_all_pooled", "risk_tolerance_pooled"]
    outcomes = ["participation", "risky_share", "share_all", "risk_tolerance"]
    eligibility = L("pension_control.csv", ["b_control", "se_control"], table="coef", spec="eligibility", sample="pooled",
                    item="own_lambda").values()
    thesis = [L("pension_control.csv", ["b", "se"], table="coef", spec="thesis", sample="pooled", item="main_lambda").values(),
              L("risky_share.csv", ["b", "se"], outcome="risky_share", spec="thesis_controls", item="chosen").values(),
              None,
              L("risky_share.csv", ["b", "se"], outcome="risk_tolerance", spec="thesis_controls", item="chosen").values()]
    lines = [row("", "(1)", "(2)", "(3)", "(4)"),
             row("", "Participation", "Risky share,", "Risky share,", "Risk tolerance"),
             row("", "", "participants", "all households", "(1--4)"),
             row("", "Probit", "OLS", "Fractional probit", "Ordered probit"), "\\midrule",
             row("Experienced return", *[num(rep(s, "b")) for s in specs]),
             row("", *[par(rep(s, "se_rep")) for s in specs]),
             row("95\\% interval", *[interval(rep(s, "lo_rep"), rep(s, "hi_rep")) for s in specs]),
             row("$\\lambda$", *[num(rep(s, "lambda"), 1) for s in specs]),
             row("$\\lambda$ within 1.92 of the best", *[lam_set(o, "pooled") for o in outcomes]) + "[6pt]",
             row("Eligible for an employer plan", num(eligibility[0]), "Yes", "Yes", "Yes"),
             row("", par(eligibility[1]), "", "", ""),
             row("Other controls", "Yes", "Yes", "Yes", "Yes"), "\\midrule",
             panel("With the thesis controls (model standard errors)", 5),
             row("Experienced return", *[num(t[0]) if t else "" for t in thesis]),
             row("", *[par(t[1]) if t else "" for t in thesis]), "\\midrule",
             row("Observations", *[num(rep(s, "n_imp1"), 0) for s in specs])]
    write("main", "Experienced returns and financial risk taking", "lcccc", lines,
          [f"{sample_text()}. Coefficient on the experienced stock return; five implicates. {REPLICATE} {LAMBDA} "
           "Column (2) is estimated on stock-market participants only and is a description, not a test: the sample is "
           "selected on the outcome of column (1), and its interval takes $\\lambda$ as given. Column (3) includes "
           "households with no equity. " + CONTROLS + " The thesis controls replace eligibility by the holding of an "
           "account-type plan and, in columns (2) and (4), add the share of liquid assets held in such plans; those "
           "rows are at the $\\lambda$ of the rows above, with " + MODEL_SE + "."])


# ---- thesis Table 3 ---------------------------------------------------------------------------------------

def periods():
    spec = {s: f"participation_{s}" for s in SAMPLES}
    common = {"pooled": "participation_pooled", "pre": "participation_pre_common", "post": "participation_post_common"}
    elig = {s: L("pension_control.csv", ["b_control", "se_control"], table="coef", spec="eligibility", sample=s,
                 item="own_lambda").values() for s in SAMPLES}
    share = lambda s, stat: num(100 * boot(s, stat), 1)                      # noqa: E731
    lines = [row("", "(1)", "(2)", "(3)"), row("", *[PERIOD[s] for s in SAMPLES]), "\\midrule",
             panel("Panel A: Each sample at the $\\lambda$ it chooses", 4),
             row("$\\lambda$", *[num(rep(spec[s], "lambda"), 1) for s in SAMPLES]),
             row("$\\lambda$ within 1.92 of the best", *[lam_set("participation", s) for s in SAMPLES]),
             row("Experienced return", *[num(rep(spec[s], "b")) for s in SAMPLES]),
             row("", *[par(rep(spec[s], "se_rep")) for s in SAMPLES]),
             row("95\\% interval, $\\lambda$ fixed", *[interval(rep(spec[s], "lo_rep"), rep(spec[s], "hi_rep")) for s in SAMPLES]),
             row("95\\% interval, $\\lambda$ searched",
                 *[interval(boot(s, "beta_chosen_p2.5"), boot(s, "beta_chosen_p97.5")) for s in SAMPLES]),
             row("$\\lambda$ across bootstrap draws: median",
                 *[num(boot(s, "lam_sum5_p50"), 1) for s in SAMPLES]),
             row("\\quad 95\\% range", *[interval(boot(s, "lam_sum5_p2.5"), boot(s, "lam_sum5_p97.5")) for s in SAMPLES]),
             row("\\quad draws with $\\lambda < 0$ (\\%)", *[share(s, "share_lambda_below_0") for s in SAMPLES]) + "[6pt]",
             panel(f"Panel B: Every sample at the pooled $\\lambda$ of {num(rep(common['pooled'], 'lambda'), 1)}", 4),
             row("Experienced return", *[num(rep(common[s], "b")) for s in SAMPLES]),
             row("", *[par(rep(common[s], "se_rep")) for s in SAMPLES]),
             row("95\\% bootstrap interval",
                 *[interval(boot(s, "beta_common_p2.5"), boot(s, "beta_common_p97.5")) for s in SAMPLES]) + "[6pt]",
             row("Eligible for an employer plan", *[num(elig[s][0]) for s in SAMPLES]),
             row("", *[par(elig[s][1]) for s in SAMPLES]),
             row("Other controls", "Yes", "Yes", "Yes"), "\\midrule",
             row("Observations", *[num(rep(spec[s], "n_imp1"), 0) for s in SAMPLES])]
    post = f"{CFG['post_start']}--{CFG['waves'][-1]}"
    write("periods", "The experience effect before and after 2008 (participation)", "lccc", lines,
          [f"{sample_text()}. Probit for stock-market participation, estimated separately on the waves before 2008 and "
           f"on {post}; coefficient on the experienced stock return. {REPLICATE} {LAMBDA} "
           f"``$\\lambda$ searched'': percentile interval over {num(boot('pooled', 'draws'), 0)} bootstrap draws "
           "(households drawn with replacement within each wave, the five implicates of a household together) with the "
           "grid search repeated in every draw. After 2008 the data do not pin $\\lambda$ down, so the standard error "
           "and the interval at a fixed $\\lambda$ understate the uncertainty; the interval with $\\lambda$ searched is "
           "the one to read. Coefficients at different $\\lambda$ are in different units: Panel B compares the periods at "
           "one $\\lambda$. The eligibility coefficient is from Panel A, with model standard errors. " + CONTROLS])


# ---- thesis Table 6 ---------------------------------------------------------------------------------------

def gains_losses():
    cols = ("pooled", "pre")
    t = lambda s, spec, item, col: g("tests_rubin.csv", col, table="gains_losses", sample=s, spec=spec, item=item)  # noqa: E731
    lines = [row("", "(1)", "(2)"), row("", *[PERIOD[s] for s in cols]), "\\midrule",
             row("$\\lambda$", *[num(t(s, "asymmetric", "gains", "lambda"), 1) for s in cols]) + "[3pt]",
             panel("Symmetric", 3),
             row("Experienced return", *[num(t(s, "symmetric", "experience", "b")) for s in cols]),
             row("", *[par(t(s, "symmetric", "experience", "se")) for s in cols]) + "[3pt]",
             panel("Gains and losses entered separately", 3)]
    for item, text in (("gains", "Experienced gains"), ("losses", "Experienced losses"),
                       ("gains_minus_losses", "Gains minus losses")):
        lines += [row(text, *[num(t(s, "asymmetric", item, "b")) for s in cols]),
                  row("", *[par(t(s, "asymmetric", item, "se")) for s in cols])]
    lines += [row("\\quad 95\\% interval", *[interval(t(s, "asymmetric", "gains_minus_losses", "lo"),
                                                       t(s, "asymmetric", "gains_minus_losses", "hi")) for s in cols]),
              row("\\quad $p$-value, equal coefficients", *[pv(t(s, "asymmetric", "gains_minus_losses", "p")) for s in cols]),
              row("Both zero: $F$", *[num(t(s, "asymmetric", "joint_zero", "stat"), 2) for s in cols]),
              row("\\quad $p$-value", *[pv(t(s, "asymmetric", "joint_zero", "p")) for s in cols]), "\\midrule",
              row("Observations", *[num(rep(f"participation_{s}", "n_imp1"), 0) for s in cols])]
    write("gains_losses", "Experienced gains and experienced losses", "lcc", lines,
          [f"{sample_text()}. Probit for stock-market participation. The experienced return is split into the weighted "
           "average of positive and of negative real returns, with the same weights. $\\lambda$ is the one the symmetric "
           "probit of the same sample chooses, so that the symmetric model is the nested null. Standard errors in "
           f"parentheses: {MODEL_SE}. The test that both coefficients are zero is the $D_1$ statistic of Li, Raghunathan "
           "and Rubin (1991). After 2008 the two components are not separately informative and are not shown. "
           + CONTROLS])


# ---- thesis Tables 7 and 8 --------------------------------------------------------------------------------

def accounts():
    cols = [(o, s) for o in ("taxable", "retirement") for s in ("pooled", "pre")]
    fixed = lambda o, s, col: g("lambda_rule.csv", col, outcome=o, sample=s, item="thesis")       # noqa: E731
    lam_fixed = fixed("taxable", "pooled", "lambda")
    lines = [row("", "\\multicolumn{2}{c}{Taxable accounts}", "\\multicolumn{2}{c}{Retirement accounts}"),
             "\\cmidrule(lr){2-3} \\cmidrule(lr){4-5}",
             row("", "(1)", "(2)", "(3)", "(4)"), row("", *[PERIOD[s] for _, s in cols]), "\\midrule",
             panel("Panel A: Each outcome and sample at the $\\lambda$ it chooses", 5),
             row("Experienced return", *[num(rep(f"{o}_{s}", "b")) for o, s in cols]),
             row("", *[par(rep(f"{o}_{s}", "se_rep")) for o, s in cols]),
             row("95\\% interval", *[interval(rep(f"{o}_{s}", "lo_rep"), rep(f"{o}_{s}", "hi_rep")) for o, s in cols]),
             row("$\\lambda$", *[num(rep(f"{o}_{s}", "lambda"), 1) for o, s in cols]),
             row("$\\lambda$ within 1.92 of the best", *[lam_set(o, s) for o, s in cols]) + "[6pt]",
             panel(f"Panel B: Every column at $\\lambda = {lam_fixed:.1f}$ (model standard errors)", 5),
             row("Experienced return", *[num(fixed(o, s, "b")) for o, s in cols]),
             row("", *[par(fixed(o, s, "se")) for o, s in cols]), "\\midrule",
             row("Observations", *[num(rep(f"{o}_{s}", "n_imp1"), 0) for o, s in cols])]
    write("accounts", "The experience effect by type of account", "lcccc", lines,
          [f"{sample_text()}. Probits for holding equity in taxable accounts (directly held stocks and stock mutual "
           "funds) and in retirement accounts (the Federal Reserve's measure of equity in retirement accounts); "
           f"coefficient on the experienced stock return. {REPLICATE} {LAMBDA} Coefficients at different $\\lambda$ are "
           f"in different units, so Panel B puts all four columns at $\\lambda = {lam_fixed:.1f}$, the value used in the "
           f"thesis; Panel B has {MODEL_SE}. After 2008 neither outcome identifies $\\lambda$ (within 1.92 of the best: "
           f"{lam_set('taxable', 'post').replace(';', ',')} for taxable accounts; {lam_set('retirement', 'post')} for "
           "retirement accounts), and no bootstrap with $\\lambda$ searched exists for these outcomes, so no post-2008 "
           "coefficient is reported. " + CONTROLS])


# ---- thesis Table 9 ---------------------------------------------------------------------------------------

def step_function():
    t = lambda s, spec, item, col: g("tests_rubin.csv", col, table="step_function", sample=s, spec=spec, item=item)  # noqa: E731
    cell = lambda s, spec, i: both(t(s, spec, f"segment{i}", "b"), t(s, spec, f"segment{i}", "se"))  # noqa: E731
    lines = [row("", "\\multicolumn{3}{c}{Coefficient on the mean return of each piece}", "", "\\multicolumn{2}{c}{Equal coefficients}"),
             "\\cmidrule(lr){2-4} \\cmidrule(lr){6-7}",
             row("", "Earliest", "Middle", "Most recent", "Recent $-$ earliest", "$F$", "$p$"), "\\midrule"]
    for s in SAMPLES:
        waves = [w for w in CFG["waves"] if (s == "pooled" or (w >= CFG["post_start"]) == (s == "post"))]
        lines.append(panel(f"{PERIOD[s]} ({waves[0]}--{waves[-1]})", 7))
        for spec, pieces, text in (("halves", 2, "Halves"), ("thirds", 3, "Thirds"), ("quarters", 4, "Quarters")):
            middle = ", ".join(cell(s, spec, i) for i in range(2, pieces)) or "--"
            lines.append(row(f"\\quad {text}", cell(s, spec, 1), middle, cell(s, spec, pieces),
                             both(t(s, spec, "recent_minus_earliest", "b"), t(s, spec, "recent_minus_earliest", "se")),
                             num(t(s, spec, "all_equal", "stat"), 2), pv(t(s, spec, "all_equal", "p"))))
    write("step_function", "A step function in place of the power weights", "lcccccc", lines,
          [f"{sample_text()}. Probit for stock-market participation in which the experienced return is replaced by the "
           "simple mean real return within each of two, three or four equal pieces of the household head's life, entered "
           f"jointly. Standard errors in parentheses: {MODEL_SE}. The test of equal coefficients (equal weights on every "
           "piece) is the $D_1$ statistic of Li, Raghunathan and Rubin (1991). No $\\lambda$ is involved. " + CONTROLS],
          size="\\footnotesize", colsep=4)


# ---- thesis Table 10 --------------------------------------------------------------------------------------

def forms():
    gaps = dict(zip([(f, s) for f in ("exp", "hyp") for s in SAMPLES], form_gaps().values()))
    name = {"power": "Power, $\\lambda$", "exp": "Exponential, $\\rho$", "hyp": "Hyperbolic, $h$"}
    lines = [row("", "Parameter", "Log-likelihood", "Gap to the power form"), "\\midrule"]
    edge = False
    for s in SAMPLES:
        lines.append(panel(PERIOD[s], 4))
        for f in ("power", "exp", "hyp"):
            at_edge = g("lambda_choice.csv", "at_grid_edge", form=f, outcome="participation", sample=s, rule="sum5") == 1
            edge = edge or at_edge
            param = g("likelihoods.csv", "param", table="forms", sample=s, form=f)
            lines.append(row(f"\\quad {name[f]}", num(param, 1 if f == "power" else 3) + ("$^{\\dagger}$" if at_edge else ""),
                             num(g("likelihoods.csv", "ll_mean5", table="forms", sample=s, form=f), 1),
                             "0" if f == "power" else num(gaps[(f, s)], 1)))
    grid = lambda f: f"{CFG[f + '_min']} to {CFG[f + '_min'] + CFG[f + '_step'] * (CFG[f + '_n'] - 1):g} in steps of {CFG[f + '_step']}"  # noqa: E731
    write("forms", "Three one-parameter forms of the weighting function", "lccc", lines,
          [f"{sample_text()}. Participation probit with the experienced return built from power weights "
           "$(\\mathrm{age} - k)^{\\lambda}$, exponential weights $e^{-\\rho k}$ or hyperbolic weights $(1 + hk)^{-1}$ on the "
           "return $k$ years before the survey, each at the parameter with the highest log-likelihood summed over the "
           f"five implicates (grids: $\\rho$ from {grid('exp')}; $h$ from {grid('hyp')}). Log-likelihoods use weights "
           "that average one and are the mean over the five implicates, so that a gap is in log points on the scale of "
           "one dataset. The three models have the same number of parameters."
           + (" $^{\\dagger}$ At the edge of its grid." if edge else "")])


# ---- thesis Table 11 --------------------------------------------------------------------------------------

def bootstrap():
    lines = [row("", "Replicate", "\\multicolumn{2}{c}{$\\lambda$ fixed}", "$\\lambda$ searched",
                 "\\multicolumn{3}{c}{$\\lambda$ chosen in the draw}"),
             "\\cmidrule(lr){3-4} \\cmidrule(lr){5-5} \\cmidrule(lr){6-8}",
             row("", "s.e.", "s.d.", "95\\% interval", "95\\% interval", "Median", "95\\% range", "$\\lambda < 0$ (\\%)"),
             "\\midrule"]
    for s in SAMPLES:
        lines.append(row(PERIOD[s], num(rep(f"participation_{s}", "se_rep")), num(boot(s, "beta_full_sd")),
                         interval(boot(s, "beta_full_p2.5"), boot(s, "beta_full_p97.5")),
                         interval(boot(s, "beta_chosen_p2.5"), boot(s, "beta_chosen_p97.5")),
                         num(boot(s, "lam_sum5_p50"), 1), interval(boot(s, "lam_sum5_p2.5"), boot(s, "lam_sum5_p97.5")),
                         num(100 * boot(s, "share_lambda_below_0"), 1)))
    lines += ["\\midrule", row("\\textit{After minus before 2008}", "", "s.d.", "95\\% interval", "", "",
                              "\\multicolumn{2}{c}{Draws below zero (\\%)}"), "\\cmidrule(lr){3-4} \\cmidrule(lr){7-8}"]
    for stem, text in (("beta_common", "Both periods at the pooled $\\lambda$"),
                       ("beta_chosen", "Each period at the $\\lambda$ of the draw")):
        lines.append(row(text, "", num(boot("post_minus_pre", f"{stem}_sd")),
                         interval(boot("post_minus_pre", f"{stem}_p2.5"), boot("post_minus_pre", f"{stem}_p97.5")), "", "",
                         f"\\multicolumn{{2}}{{c}}{{{num(100 * boot('post_minus_pre', f'{stem}_share_below_0'), 1)}}}"))
    write("bootstrap", "Bootstrap of the experience coefficient with the search for $\\lambda$ repeated in every draw",
          "lccccccc", lines,
          [f"{sample_text()}. {num(boot('pooled', 'draws'), 0)} draws; households are drawn with replacement within each "
           "wave, the five implicates of a household together, and the same draws are used for the three samples. In "
           "every draw and sample the participation probit is estimated at each $\\lambda$ of the grid on each implicate "
           "and $\\lambda$ is chosen by the summed log-likelihood. ``$\\lambda$ fixed'': the coefficient of the draw at the "
           "$\\lambda$ the full sample chooses. ``$\\lambda$ searched'': the coefficient at the $\\lambda$ the draw "
           "chooses. Intervals are percentile intervals. The replicate standard error is that of Table~\\ref{tab:periods}."],
          size="\\footnotesize", colsep=4)


# ---- Step 2.1 ---------------------------------------------------------------------------------------------

def age_profiles():
    a = lambda model, lambdas, stat, col: g("age_profiles.csv", col, model=model, lambdas=lambdas, stat=stat)  # noqa: E731
    name = {"common": "Common", "tilt": "Common plus tilt", "period": "Period-specific", "split": "Two subsamples"}
    lines = [row("Age profile", "Before 2008", "After 2008", "After $-$ before", "$p$", "Log-lik.", "Par."),
             "\\midrule"]
    blocks = [("common", ("common", "tilt", "period", "split")), ("periods", ("common", "tilt", "period", "split")),
              ("own", ("common",))]
    for lambdas, models in blocks:
        pre, post = a(models[0], lambdas, "b_pre", "lambda_pre"), a(models[0], lambdas, "b_post", "lambda_post")
        title = (f"$\\lambda = {pre:.1f}$ in both periods" if lambdas == "common" else
                 f"$\\lambda = {pre:.1f}$ before and {post:.1f} after 2008"
                 + (" (chosen by the common-profile model)" if lambdas == "own" else ""))
        lines.append(panel(title, 7))
        for m in models:
            lines.append(row(f"\\quad {name[m]}", *[both(a(m, lambdas, stat, "est"), a(m, lambdas, stat, "se_rep"))
                                                    for stat in ("b_pre", "b_post", "diff")],
                             pv(a(m, lambdas, "diff", "p_rep")), num(a(m, lambdas, "ll_mean5", "est"), 1),
                             num(a(m, lambdas, "k", "est"), 0)))
    tilt = L("age_profiles.csv", ["est", "se"], model="tilt", lambdas="periods", stat="tilt").values()
    write("age_profiles", "The two slopes under different age profiles", "lcccccc", lines,
          [f"{sample_text()}. One participation probit on all waves with a slope on the experienced return before 2008 "
           "and another after, common control coefficients and year effects; ``two subsamples'' frees every coefficient. "
           "The age profile is a set of age dummies: common to both periods, common with a linear tilt in age after 2008, "
           f"or separate for each period. {REPLICATE} $p$: test that the two slopes are equal. Log-likelihood: mean of "
           "the five implicates, weights averaging one. Every standard error holds $\\lambda$ fixed; after 2008 that "
           "understates the uncertainty (Table~\\ref{tab:periods}). The estimated tilt at $\\lambda$ of "
           f"{a('tilt', 'periods', 'b_pre', 'lambda_pre'):.1f} and {a('tilt', 'periods', 'b_post', 'lambda_post'):.1f} is "
           f"{num(tilt[0], 4)} ({num(tilt[1], 4)}, model standard error) per ten years of age. Par.: number of "
           "parameters."], size="\\footnotesize", colsep=3.5)


# ---- Step 2.2 ---------------------------------------------------------------------------------------------

def strength():
    f = lambda model, item, stat, col: g("strength.csv", col, panel="fixed", model=model, item=item, stat=stat)  # noqa: E731
    lines = [row("$\\lambda$ (both periods)", "Age profile", "Before 2008", "After 2008", "After $-$ before", "$p$"), "\\midrule"]
    for item in ("pooled", "fixed1", "fixed2", "fixed3"):
        for model, text in (("common", "Common"), ("period", "Period-specific")):
            lam = f(model, item, "diff", "lambda")
            lines.append(row(num(lam, 1) + (" (pooled choice)" if item == "pooled" else ""), text,
                             *[both(f(model, item, stat, "est"), f(model, item, stat, "se_rep")) for stat in ("b_pre", "b_post", "diff")],
                             pv(f(model, item, "diff", "p_rep"))))
    write("strength", "The two slopes at one $\\lambda$", "llcccc", lines,
          [f"{sample_text()}. The two slopes of the two-period probit of Table~\\ref{{tab:age_profiles}} with the same "
           f"$\\lambda$ in both periods. {REPLICATE} $p$: test of equal slopes. Slopes at one $\\lambda$ are in the same "
           "units; every row is conditional on its $\\lambda$, which the post-2008 data do not pin down "
           "(Table~\\ref{tab:periods})."], size="\\footnotesize")


def standardised_effect():
    s = lambda item, stat, col="est", panel="standardised": g("strength.csv", col, panel=panel, model="split", item=item, stat=stat)  # noqa: E731
    pts = lambda item, stat: f"{num(100 * s(item, stat), 1)} {par(100 * s(item, stat, 'se_rep'), 1)}"  # noqa: E731
    effect = [row("", "", "", "\\multicolumn{2}{c}{All waves together}", "\\multicolumn{2}{c}{Within waves}"),
              "\\cmidrule(lr){4-5} \\cmidrule(lr){6-7}",
              row("$\\lambda$", "Period", "Marginal effect", "p90 $-$ p10", "Effect (points)", "p90 $-$ p10", "Effect (points)"),
              "\\midrule"]
    for item, text in (("own", "its own"), ("common", "pooled choice")):
        for p in ("pre", "post"):
            effect.append(row(f"{num(s(item, f'ame_{p}', 'lambda'), 1)} ({text})", PERIOD[p],
                              both(s(item, f"ame_{p}"), s(item, f"ame_{p}", "se_rep")), num(s(item, f"spread_{p}"), 4),
                              pts(item, f"delta_{p}"), num(s(item, f"spread_w_{p}"), 4), pts(item, f"delta_w_{p}")))
        effect.append(row("", "After $-$ before", "", "", pts(item, "delta_diff"), "", pts(item, "delta_w_diff")))
    b = lambda stat: 100 * s("search", stat, panel="bootstrap")           # noqa: E731
    effect += ["\\midrule", panel("With $\\lambda$ searched in every bootstrap draw: 95\\% interval", 7)]
    for p, text in (("pre", "Before 2008"), ("post", "After 2008"), ("diff", "After $-$ before")):
        effect.append(row("", text, "", "", interval(b(f"delta_{p}_p2.5"), b(f"delta_{p}_p97.5"), 1), "",
                          interval(b(f"delta_w_{p}_p2.5"), b(f"delta_w_{p}_p97.5"), 1)))
    effect.append(row("", "\\multicolumn{2}{l}{Draws with a smaller effect after 2008 (\\%)}", "",
                      num(b("delta_diff_share_below_0"), 1), "", num(b("delta_w_diff_share_below_0"), 1)))
    write("standardised_effect", "The standardised experience effect before and after 2008", "llccccc", effect,
          [f"{sample_text()}. The standardised effect, in percentage points of participation, is the average marginal "
           "effect of the experienced return times the gap between its 90th and 10th percentiles, in each subsample; "
           "it can be compared across $\\lambda$. ``Within waves'' measures the experienced return from its mean in the "
           f"survey wave, the variation the slope is estimated from. {REPLICATE} The gap is treated as a known scale. "
           "The bootstrap rows rebuild the effect of each draw at the $\\lambda$ the draw chooses and give percentile "
           "intervals; they are the ones to read after 2008."], size="\\footnotesize", colsep=4)


# ---- Steps 1.5, 1.4, 1.7 ----------------------------------------------------------------------------------

def pension_control():
    c = lambda spec, s, item, col: g("pension_control.csv", col, table="coef", spec=spec, sample=s, item=item)  # noqa: E731
    name = {"eligibility": "Eligible (main)", "thesis": "Holds a plan (thesis)", "offered": "Employer offers a plan",
            "none": "None"}
    lines = [row("", "", "\\multicolumn{2}{c}{At the main $\\lambda$}", "\\multicolumn{2}{c}{At its own $\\lambda$}", "Coefficient"),
             "\\cmidrule(lr){3-4} \\cmidrule(lr){5-6}",
             row("Pension control", "Sample", "$\\lambda$", "Coefficient", "$\\lambda$", "Coefficient", "on the control"),
             "\\midrule"]
    for spec in ("eligibility", "thesis", "offered", "none"):
        for i, s in enumerate(SAMPLES):
            control = c(spec, s, "own_lambda", "b_control")
            lines.append(row(name[spec] if i == 0 else "", PERIOD[s], num(c(spec, s, "main_lambda", "lambda"), 1),
                             both(c(spec, s, "main_lambda", "b"), c(spec, s, "main_lambda", "se")),
                             num(c(spec, s, "own_lambda", "lambda"), 1),
                             both(c(spec, s, "own_lambda", "b"), c(spec, s, "own_lambda", "se")),
                             both(control, c(spec, s, "own_lambda", "se_control")) if not math.isnan(control) else "--"))
    write("pension_control", "The experience effect under each pension control", "llccccc", lines,
          [f"{sample_text()}. Participation probit, coefficient on the experienced return, under four controls for "
           "account-type employer plans: the head or the spouse is in a plan on the current job or eligible for one "
           "(the main specification); the household holds such a plan (the thesis control, which is partly the "
           "outcome); the employer offers a plan; no such control. Defined-benefit coverage is a control in every row. ``Main "
           "$\\lambda$'': the $\\lambda$ the main specification chooses in that sample, so that only the control differs "
           "between rows. ``Own $\\lambda$'': the $\\lambda$ the row's own specification chooses. Standard errors in "
           f"parentheses: {MODEL_SE}. After 2008 every coefficient is conditional on a $\\lambda$ the data do not pin "
           "down (Table~\\ref{tab:periods})."], size="\\footnotesize", colsep=4)


def standard_errors():
    rows = [("Participation", "participation"), ("Taxable accounts", "taxable"), ("Retirement accounts", "retirement")]
    lines = [row("Outcome", "Sample", "$\\lambda$", "Coefficient", "Model", "Clustered", "Replicate", "Replicate / model"),
             "\\midrule"]
    specs = [(text if s == "pooled" else "", PERIOD[s], f"{o}_{s}") for text, o in rows for s in ("pooled", "pre")]
    specs.insert(2, ("", PERIOD["post"], "participation_post"))
    specs += [("Risky share, participants", "Pooled", "risky_share_pooled"),
              ("Risky share, all households", "Pooled", "share_all_pooled"), ("Risk tolerance", "Pooled", "risk_tolerance_pooled")]
    for text, sample, spec in specs:
        lines.append(row(text, sample, num(rep(spec, "lambda"), 1), num(rep(spec, "b")), num(rep(spec, "se_model")),
                         num(rep(spec, "se_cluster")) or "--", num(rep(spec, "se_rep")),
                         num(rep(spec, "se_rep") / rep(spec, "se_model"), 2)))
    write("standard_errors", "Three standard errors for the main coefficients", "llcccccc", lines,
          [f"{sample_text()}. Coefficient on the experienced return at the $\\lambda$ each outcome and sample chooses. "
           "Model: heteroskedasticity-robust, combined over the five implicates with Rubin's rules. Clustered: the same "
           "with clusters of survey wave by five-year birth cohort (participation outcomes only). Replicate: the Federal "
           "Reserve's 999 replicate weights on the first implicate plus the imputation variance; these are the standard "
           "errors of the other tables. All three hold $\\lambda$ fixed. No post-2008 row is shown for the two account "
           "types (Table~\\ref{tab:accounts})."], size="\\footnotesize", colsep=4)


def probit_scale():
    p = lambda tab, s, item, stat, col="est": g("probit_scale.csv", col, table=tab, sample=s, item=item, stat=stat)  # noqa: E731
    measures = (("b", "Probit coefficient"), ("ame", "Average marginal effect"),
                ("ratio_college", "Ratio to the college coefficient"), ("lpm", "Linear probability model"))
    lines = [row("Measure", "$\\lambda$ before, after", "Before 2008", "After 2008", "After $-$ before", "$t$"), "\\midrule"]
    for item in ("common", "own"):
        for stat, text in measures:
            d, se = p("probit", "diff", item, stat), p("probit", "diff", item, stat, "se")
            lines.append(row(text, f"{num(p('probit', 'pre', item, stat, 'lambda'), 1)}, {num(p('probit', 'post', item, stat, 'lambda'), 1)}",
                             *[both(p("probit", s, item, stat), p("probit", s, item, stat, "se")) for s in ("pre", "post")],
                             both(d, se), num(d / se, 2)))
        if item == "common":
            lines.append("\\addlinespace")
    h = lambda stat, col="est": p("hetprobit", "pooled", "common", stat, col)          # noqa: E731
    lam = p("hetprobit", "pooled", "common", "lnsigma", "lambda")
    lines += ["\\midrule",
              row(f"\\textit{{Pooled model, $\\lambda = {lam:.1f}$}}", "", "Experienced return", "$\\times$ after 2008", "$\\omega$",
                  "Log-lik."),
              row("Probit", "", both(h("b_probit"), h("b_probit", "se")), both(h("d_probit"), h("d_probit", "se")), "0 (fixed)",
                  num(h("ll_probit"), 1)),
              row("Heteroskedastic probit", "", both(h("b_het"), h("b_het", "se")), both(h("d_het"), h("d_het", "se")),
                  both(h("lnsigma"), h("lnsigma", "se")), num(h("ll_het"), 1))]
    write("probit_scale", "Is the scale of the probit different after 2008?", "lccccc", lines,
          [f"{sample_text()}. Upper part: four measures of the experience effect that depend on the probit's error "
           "variance in different ways, estimated on the two subsamples at one common $\\lambda$ and at each period's own. "
           "Lower part: one probit on all waves with an interaction of the experienced return with the post-2008 period, "
           "and the same with an error standard deviation of $e^{\\omega}$ after 2008; log-likelihood as the mean of the "
           f"five implicates. Standard errors in parentheses: {MODEL_SE}; they hold $\\lambda$ fixed, which after 2008 "
           "understates the uncertainty (Table~\\ref{tab:periods})."], size="\\footnotesize", colsep=4)


def controls():
    p = lambda s, stat, col="est": g("probit_scale.csv", col, table="controls", sample=s, item="common", stat=stat)  # noqa: E731
    names = (("educ_hs", "High school"), ("educ_somecol", "Some college"), ("educ_college", "College degree"),
             ("race_white", "White non-Hispanic"), ("married_d", "Married"), ("retired", "Retired"),
             ("self_employed", "Self-employed"), ("has_db_pension", "Defined-benefit coverage"),
             ("plan_eligible", "Eligible for an employer plan"))
    lines = [row("", "Before 2008", "After 2008", "After / before"), "\\midrule"]
    for stat, text in names:
        pre, post = p("pre", stat), p("post", stat)
        lines.append(row(text, both(pre, p("pre", stat, "se")), both(post, p("post", stat, "se")),
                         num(post / pre, 2) if abs(pre) > 2 * p("pre", stat, "se") else "--"))
    lam = p("pre", "educ_hs", "lambda")
    write("controls", "Control coefficients before and after 2008", "lccc", lines,
          [f"{sample_text()}. Coefficients of the participation probits of the two subsamples, both at $\\lambda = "
           f"{lam:.1f}$ (the pooled choice). Education is relative to no high-school diploma. Standard errors in "
           f"parentheses: {MODEL_SE}. The last column is shown where the pre-2008 coefficient is at least twice its "
           "standard error; a pure change in the scale of the probit would give the same ratio in every row. Not shown: "
           "age dummies, year effects, income, liquid assets by year, and children."])


# ---- appendix: what changed since the thesis --------------------------------------------------------------

def bridge():
    b = pd.read_csv(TABLES / "bridge_table.csv", dtype={"sample": str})
    targets = pd.read_csv(ROOT / "config" / "thesis_targets.csv")

    def cell(profile, outcome, sample, rule="thesis"):
        r = b[(b.profile == profile) & (b.outcome == outcome) & (b["sample"] == sample) & (b.rule == rule)]
        assert len(r) == 1, (profile, outcome, sample, rule)
        return both(r.b.iloc[0], r.se.iloc[0])

    def printed(outcome, sample):
        r = targets[(targets.outcome == outcome) & (targets["sample"] == sample)]
        assert len(r) == 1
        return both(r.b.iloc[0], r.se.iloc[0])

    steps = str(CFG["bridge_steps"]).split()
    text = {"thesis": "The thesis, rebuilt from raw data", "educ": "Education from the category variable",
            "deflation": "Dollars deflated once, not twice", "risk": "Risk tolerance on the scale described",
            "reteq": "Retirement equity from the Fed's measure", "timing": "Return histories end the year before the survey",
            "vintage": "Extracts in 2025 dollars"}
    lam = {s: CFG[f"thesis_lambda_{s}"] for s in SAMPLES}
    lines = [row("", "", *[PERIOD[s] for s in SAMPLES]),
             row("", "Change", *[f"$\\lambda = {lam[s]:.1f}$" for s in SAMPLES]), "\\midrule",
             row("", "Thesis as printed", *[printed("participation", s) for s in SAMPLES])]
    lines += [row(i, text[step], *[cell(step, "participation", s) for s in SAMPLES]) for i, step in enumerate(steps)]
    n = len(steps)
    pc = lambda spec, s: L("pension_control.csv", ["b", "se", "lambda"], table="coef", spec=spec, sample=s, item="own_lambda").values()  # noqa: E731
    tagged = lambda v: f"{both(v[0], v[1])} [{num(v[2], 1)}]"                 # noqa: E731
    lines += ["\\midrule", panel("Changes of method, each sample at the $\\lambda$ it chooses [in brackets]", 5),
              row(n, "$\\lambda$ from five implicates, grid from $-1$", *[tagged(pc("thesis", s)) for s in SAMPLES]),
              row(n + 1, "Eligibility replaces plan holding as control", *[tagged(pc("eligibility", s)) for s in SAMPLES]),
              row(n + 2, "Replicate-weight standard errors",
                  *[tagged([rep(f"participation_{s}", c) for c in ("b", "se_rep", "lambda")]) for s in SAMPLES])]
    write("bridge", "From the thesis to the corrected estimates: participation", "rlccc", lines,
          [f"{sample_text()}. Coefficient on the experienced return in the participation probit; each row changes one "
           f"thing in the row above and keeps everything else. Rows 0 to {n - 1} keep the regressions, the $\\lambda$ and "
           f"the inference of the thesis ({MODEL_SE}), so that only the listed correction moves a number. Row 0 "
           "reproduces the thesis from the raw files. The last three rows change the method. The post-2008 column at a "
           "fixed $\\lambda$ is shown to trace the thesis number; at any fixed $\\lambda$ its uncertainty is understated "
           "(Table~\\ref{tab:periods})."], size="\\footnotesize")
    other = [row("", "Risky share", "Risk tolerance", "\\multicolumn{2}{c}{Taxable accounts}", "\\multicolumn{2}{c}{Retirement accounts}"),
             "\\cmidrule(lr){4-5} \\cmidrule(lr){6-7}",
             row("", "Pooled", "Pooled", "Pooled", "Before 2008", "Pooled", "Before 2008"),
             row("", f"$\\lambda = {CFG['thesis_lambda_share']:.1f}$", f"$\\lambda = {CFG['thesis_lambda_risk']:.1f}$",
                 *[f"$\\lambda = {CFG['thesis_lambda_account']:.1f}$"] * 4), "\\midrule"]
    keys = [("risky_share", "pooled"), ("risk_tolerance", "pooled"), ("taxable", "pooled"), ("taxable", "pre"),
            ("retirement", "pooled"), ("retirement", "pre")]
    other.append(row("Thesis as printed", *[printed(o, s) for o, s in keys]))
    other += [row(i, *[cell(step, o, s) for o, s in keys]) for i, step in enumerate(steps)]
    write("bridge_other", "From the thesis to the corrected estimates: the other regressions", "lcccccc", other,
          [f"{sample_text()}. The rows of Table~\\ref{{tab:bridge}}, numbered as there, for the other regressions of the "
           f"thesis at the $\\lambda$ the thesis used; {MODEL_SE}. Risk tolerance changes sign in row 3 because the thesis "
           "regression ran on the survey question as asked, in which a higher answer means less tolerance. The "
           "post-2008 columns of the account split are omitted (Table~\\ref{tab:accounts})."], size="\\footnotesize", colsep=4)


def bridge_descriptive():
    targets = pd.read_csv(ROOT / "config" / "thesis_targets.csv")

    def printed(outcome, sample, col="b"):
        r = targets[(targets.outcome == outcome) & (targets["sample"] == sample)]
        assert len(r) == 1, (outcome, sample)
        return r[col].iloc[0]

    s = lambda tab, sample, variable, stat, col="value": g("summary.csv", col, table=tab, sample=sample, variable=variable, stat=stat)  # noqa: E731
    lines = [row("", "Thesis as printed", "This version"), "\\midrule", panel("Households (Table~\\ref{tab:summary})", 3)]
    for text, outcome, variable in (("Holds stocks", "mean_stock_participation", "stock_participation"),
                                    ("\\quad in taxable accounts", "mean_taxable_participation", "taxable_participation"),
                                    ("\\quad in retirement accounts", "mean_retirement_participation", "retirement_participation")):
        lines.append(row(text, num(printed(outcome, "pooled")), num(s("stats", "all", variable, "mean"))))
    lines.append(row("Mean income (\\$)", num(printed("mean_real_income", "pooled"), 0), num(s("stats", "all", "real_income", "mean"), 0)) + "[3pt]")
    lines.append(panel("Correlation across waves of the old-minus-young differences in experienced returns and in participation", 3))
    for sample, text in (("pooled", "All waves"), ("pre", "Waves before 2008"), ("post", "Waves after 2008")):
        lines.append(row(f"\\quad {text} ({num(s('corr', sample, 'old_minus_young', 'corr', 'n'), 0)})",
                         num(printed("corr_old_young", sample)), num(s("corr", sample, "old_minus_young", "corr"))))
    lines.append(row("\\quad $\\lambda$ of the experienced return", num(printed("corr_old_young", "pooled", "lambda"), 1),
                     num(s("lambda", "pooled", "experience", "lambda"), 1)))
    write("bridge_descriptive", "From the thesis to this version: descriptive numbers", "lcc", lines,
          [f"{sample_text()}. The thesis computed these numbers on the first implicate; here each is the mean over the "
           "five implicates, and dollar amounts are in the dollars of the Federal Reserve's extract "
           f"({CFG['extract_vintage'][-7:-3]}). Behind the differences: the thesis deflated dollar amounts twice; it built retirement "
           "equity as a residual, which counted some households without retirement equity as holders; and its return "
           "histories ended a year early. The correlations are those of Figures~\\ref{fig:old_young} and "
           f"\\ref{{fig:old_young_periods}}: old heads are over {CFG['old_above']}, young heads {CFG['young_upto']} or "
           "younger; the number of waves is in parentheses. The thesis drew the figures at a fixed $\\lambda$, this "
           "version at the $\\lambda$ of the pooled participation probit. The change in the correlation is not "
           "attributed to one of these causes."])


TABLE_FUNCTIONS = {f.__name__: f for f in (summary, main, periods, gains_losses, accounts, step_function, forms, bootstrap,
                                           age_profiles, strength, standardised_effect, pension_control, standard_errors,
                                           probit_scale, controls, bridge, bridge_descriptive)}

if __name__ == "__main__":
    names = sys.argv[1:] or list(TABLE_FUNCTIONS)
    unknown = [n for n in names if n not in TABLE_FUNCTIONS]
    if unknown:
        sys.exit(f"no such table: {', '.join(unknown)}. Tables: {', '.join(TABLE_FUNCTIONS)}")
    for n in names:
        TABLE_FUNCTIONS[n]()
