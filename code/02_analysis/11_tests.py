"""Step 1.1, Python part: every test combined across the five implicates (thesis Tables 6 and 9).

    python code/02_analysis/11_tests.py python    the tests computed in Python (the prototype and the check)
                                                  -> output/tables/tests_rubin_python.csv
    python code/02_analysis/11_tests.py compare   Stata's output/tables/tests_rubin.csv (11_tests.do)
                                                  against the Python numbers; fails if they differ
    python code/02_analysis/11_tests.py table     output/tables/tests_rubin.md, from the Stata numbers

Gains and losses (Table 6): the participation probit with the experienced return split into its gain
and loss parts. The difference of the two coefficients and its variance are computed on each implicate
from that implicate's covariance matrix and combined with Rubin's rules; the joint test uses D1 of
Li, Raghunathan and Rubin (1991). Step function (Table 9): average returns in S equal pieces of each
history; "all pieces equal" is a D1 test with S-1 restrictions. The rows ending in _imp1 repeat what the
thesis did (a Wald test on implicate 1 alone) on the corrected data, for comparison.
Lambda: lambda_rule in config/config.do (code/lib/lambda_rule.py). Run from the project root.
"""
import sys
from pathlib import Path

import numpy as np
import pandas as pd
from scipy.stats import chi2, t as t_dist

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "code" / "lib"))

from analysis_data import PENSION_COLUMNS, check_lookup, load_analysis    # noqa: E402
from compare import compare_tables                                        # noqa: E402
from config import load_profile                                           # noqa: E402
from estimate import (SAMPLES, add_weights, combine_coefficients, contrast, fit_implicates,   # noqa: E402
                      sample_mask, wald_one_implicate)
from experience import SHIFT, forms_table, lambda_index                    # noqa: E402
from lambda_rule import chosen_lambda                                      # noqa: E402
from rubin import rubin_interval, rubin_scalar, rubin_wald                 # noqa: E402

TABLES = ROOT / "output" / "tables"
SPEC_NAMES = {2: "halves", 3: "thirds", 4: "quarters"}
COLUMNS = ["table", "sample", "spec", "lambda", "item", "b", "se", "stat", "df1", "df2", "p", "lo", "hi"]
KEYS = ["table", "sample", "spec", "item"]


def row(table, sample, spec, lam, item, **values):
    return {"table": table, "sample": sample, "spec": spec, "lambda": lam, "item": item, **values}


def coefficient_rows(table, sample, spec, lam, fits, names):
    out = []
    for name, c in combine_coefficients(fits, names).items():
        lo, hi = rubin_interval(c)
        out.append(row(table, sample, spec, lam, name, b=c.b, se=c.se, stat=c.b / c.se, df2=c.df,
                       p=2 * t_dist.sf(abs(c.b / c.se), c.df), lo=lo, hi=hi))
    return out


def difference_row(table, sample, spec, lam, item, fits, R):
    """One linear combination: Rubin's rules on the per-implicate value and variance (plan Step 1.1)."""
    q, u = contrast(fits, R)
    c = rubin_scalar(q[:, 0], u[:, 0, 0])
    lo, hi = rubin_interval(c)
    return row(table, sample, spec, lam, item, b=c.b, se=c.se, stat=c.b / c.se, df2=c.df,
               p=2 * t_dist.sf(abs(c.b / c.se), c.df), lo=lo, hi=hi)


def joint_rows(table, sample, spec, lam, item, fits, R):
    """D1 across the five implicates, and the thesis version (Wald chi-squared on implicate 1)."""
    R = np.atleast_2d(R)
    w = rubin_wald(*contrast(fits, R))
    x = wald_one_implicate(fits[0], R)
    return [row(table, sample, spec, lam, item, stat=w.stat, df1=w.k, df2=w.df, p=w.p),
            row(table, sample, spec, lam, item + "_imp1", stat=x, df1=len(R), p=chi2.sf(x, len(R)))]


def gains_losses_lambda(cfg, sample):
    """Thesis: one lambda (the pooled one) in all three samples. Step 1.3 rule: the lambda that the
    participation probit of the same sample chooses, so that the symmetric model is the nested null."""
    return chosen_lambda(cfg, "participation", "pooled" if cfg["lambda_rule"] == "thesis" else sample)


def run_python():
    cfg = load_profile("main")
    specs = [int(s) for s in str(cfg["segment_specs"]).split()]
    lams = {s: gains_losses_lambda(cfg, s) for s in SAMPLES}
    need = sorted({lambda_index(l, cfg) for l in lams.values()})
    a_cols = [f"{stub}_{j}" for j in need for stub in ("A", "Apos", "Aneg")]
    check_lookup(cfg, cfg["derived"])
    pension = cfg["pension_control"]
    df = add_weights(load_analysis(a_cols, cfg["educ_coding"], derived=cfg["derived"], extra=PENSION_COLUMNS))

    # Segment averages, built here from the return series (Stata builds its own: experience_forms.dta)
    r = pd.read_stata(cfg["derived"] / "returns_annual.dta").dropna(subset=["real_return"])
    returns = pd.Series(r.real_return.to_numpy(float), index=r.year.astype(int))
    seg = forms_table(returns, cfg["waves"], range(cfg["age_min"], cfg["age_max"] + 1), specs, {},
                      SHIFT[cfg["return_timing"]])
    df = df.merge(seg, on=["year", "age"], how="left", validate="many_to_one")

    out = []
    for sample in SAMPLES:
        mask = sample_mask(df, sample, cfg)
        lam = lams[sample]
        j = lambda_index(lam, cfg)
        out += coefficient_rows("gains_losses", sample, "symmetric", lam,
                                fit_implicates(df, mask, [f"A_{j}"], pension=pension), ["experience"])
        fits = fit_implicates(df, mask, [f"Apos_{j}", f"Aneg_{j}"], pension=pension)
        out += coefficient_rows("gains_losses", sample, "asymmetric", lam, fits, ["gains", "losses"])
        out.append(difference_row("gains_losses", sample, "asymmetric", lam, "gains_minus_losses", fits, [1, -1]))
        out += joint_rows("gains_losses", sample, "asymmetric", lam, "equal", fits, [1, -1])
        out += joint_rows("gains_losses", sample, "asymmetric", lam, "joint_zero", fits, np.eye(2))
        for S in specs:
            names = [f"seg{S}_{s}" for s in range(1, S + 1)]
            fits = fit_implicates(df, mask, names, pension=pension)
            spec = SPEC_NAMES[S]
            out += coefficient_rows("step_function", sample, spec, np.nan, fits, [f"segment{s}" for s in range(1, S + 1)])
            ends = np.zeros(S)
            ends[-1], ends[0] = 1, -1
            out.append(difference_row("step_function", sample, spec, np.nan, "recent_minus_earliest", fits, ends))
            R = np.column_stack([-np.ones(S - 1), np.eye(S - 1)])       # segment s = segment 1, s = 2..S
            out += joint_rows("step_function", sample, spec, np.nan, "all_equal", fits, R)
        print(f"{sample}: done", flush=True)
    res = pd.DataFrame(out, columns=COLUMNS)
    res.to_csv(TABLES / "tests_rubin_python.csv", index=False, float_format="%.10g")
    print(res.to_string(index=False, float_format=lambda x: f"{x:.4f}"))


def run_compare():
    # df2 can be very large when the implicates barely differ, so it is compared in relative terms
    compare_tables(TABLES / "tests_rubin.csv", TABLES / "tests_rubin_python.csv", KEYS, relative=("df2",))


def stars(p):
    return "***" if p < 0.01 else "**" if p < 0.05 else "*" if p < 0.10 else ""


def run_table():
    cfg = load_profile("main")
    t = pd.read_csv(TABLES / "tests_rubin.csv").set_index(KEYS)
    label = {"pooled": "Pooled", "pre": f"Before 2008", "post": "After 2008"}
    est = lambda r: f"{r.b:.3f} ({r.se:.3f})"
    out = ["<!-- Written by code/02_analysis/11_tests.py from output/tables/tests_rubin.csv (Stata). Do not edit by hand. -->", "",
           f"Lambda rule: `{cfg['lambda_rule']}`. Five implicates, SCF weights, robust standard errors within each "
           "implicate, Rubin's rules. Intervals are 95%, from the t distribution with Rubin's degrees of freedom.", "",
           "**Gains and losses (thesis Table 6).** Participation probit; the experienced return is split into the part "
           "from years with a positive real return and the part from years with a negative one.", "",
           "| Sample | Lambda | Symmetric | Gains | Losses | Gains minus losses | 95% interval | p (equal) | Joint F, both zero | Thesis method: chi2 on implicate 1 |",
           "| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |"]
    for s in SAMPLES:
        g = lambda spec, item: t.loc[("gains_losses", s, spec, item)]
        d, j, x = g("asymmetric", "gains_minus_losses"), g("asymmetric", "joint_zero"), g("asymmetric", "equal_imp1")
        out.append(f"| {label[s]} | {g('symmetric', 'experience')['lambda']:.1f} | {est(g('symmetric', 'experience'))} | "
                   f"{est(g('asymmetric', 'gains'))} | {est(g('asymmetric', 'losses'))} | {est(d)} | "
                   f"{d.lo:.2f} to {d.hi:.2f} | {d.p:.3f} | {j.stat:.2f} (p = {j.p:.4f}) | {x.stat:.3f} (p = {x.p:.3f}) |")
    out += ["", "**Step function (thesis Table 9).** Coefficients on the plain average return in each of S equal pieces of "
            "the household head's history, earliest piece first. \"All equal\" is the D1 test of Li, Raghunathan and "
            "Rubin (1991), compared with an F distribution.", "",
            "| Sample | Pieces | Coefficients, earliest to most recent | Most recent minus earliest | 95% interval | All equal: F (df) | p | Thesis method: chi2 on implicate 1 (p) |",
            "| --- | --- | --- | --- | --- | --- | --- | --- |"]
    for s in SAMPLES:
        for S, spec in SPEC_NAMES.items():
            if ("step_function", s, spec, "all_equal") not in t.index:
                continue
            g = lambda item: t.loc[("step_function", s, spec, item)]
            coefs = "; ".join(f"{g(f'segment{k}').b:.3f}{stars(g(f'segment{k}').p)} ({g(f'segment{k}').se:.3f})" for k in range(1, S + 1))
            d, a, x = g("recent_minus_earliest"), g("all_equal"), g("all_equal_imp1")
            out.append(f"| {label[s]} | {S} | {coefs} | {est(d)} | {d.lo:.2f} to {d.hi:.2f} | "
                       f"{a.stat:.2f} ({a.df1:.0f}, {a.df2:.0f}) | {a.p:.4f} | {x.stat:.2f} ({x.p:.4f}) |")
    out += ["", "Stars on single coefficients: *** p < 0.01, ** p < 0.05, * p < 0.10."]
    (TABLES / "tests_rubin.md").write_text("\n".join(out) + "\n")
    print("\n".join(out))


if __name__ == "__main__":
    mode = sys.argv[1] if len(sys.argv) == 2 else ""
    {"python": run_python, "compare": run_compare, "table": run_table}.get(mode, lambda: sys.exit(__doc__))()
