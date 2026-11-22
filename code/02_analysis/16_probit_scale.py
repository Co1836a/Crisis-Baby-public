"""Step 1.7, Python part: could a change in the probit's scale explain a fall in the coefficient after 2008?

    python code/02_analysis/16_probit_scale.py python    computed in Python -> output/tables/probit_scale_python.csv
    python code/02_analysis/16_probit_scale.py compare   Stata's output/tables/probit_scale.csv (16_probit_scale.do)
                                                         against the Python numbers; fails if they differ
    python code/02_analysis/16_probit_scale.py table     output/tables/probit_scale.md, from the Stata numbers

A probit fixes the error variance at one, so its coefficients are the latent coefficients divided by the
error standard deviation of the sample. If unobserved differences between households grew after 2008, every
post-2008 coefficient shrinks without any change in behaviour (Allison 1999; Williams 2009). Four checks,
none of which depends on that scale in the same way:
    ame            average marginal effect of the experienced return, before and after 2008
    ratio_college  its coefficient over the coefficient on a college degree: the scale cancels
    lpm            its coefficient in a linear probability model
    hetprobit      one pooled probit with the experienced return, its interaction with the post-2008
                   period and an error standard deviation of exp(omega x post-2008)
The first three compare the two subsamples, at one common lambda (the pooled choice; item common), since
coefficients at different lambdas are in different units, and at each sample's own lambda (item own). The
controls table lists the coefficients on the main controls before and after 2008: under a pure change of
scale they would all shrink by the same factor.
"""
import sys
from pathlib import Path

import numpy as np
import pandas as pd

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "code" / "lib"))

from analysis_data import PENSION_CONTROLS, thesis_design             # noqa: E402
from compare import compare_tables                                    # noqa: E402
from config import load_profile                                       # noqa: E402
from estimate import IMPLICATES, fit_implicates, sample_mask          # noqa: E402
from experience import lambda_index                                   # noqa: E402
from lambda_rule import chosen_lambda                                 # noqa: E402
from models import fit_hetprobit                                      # noqa: E402
from probit import fit_probit                                         # noqa: E402
from rubin import rubin_scalar                                        # noqa: E402

TABLES = ROOT / "output" / "tables"
KEYS = ["table", "sample", "item", "stat"]
COLUMNS = KEYS + ["lambda", "est", "se"]
PERIODS = ["pre", "post"]
STABLE = "educ_college"                # the control whose coefficient is the yardstick of the ratio


def shown_controls(cfg):
    return (["educ_hs", "educ_somecol", "educ_college", "married_d", "race_white", "retired", "self_employed"]
            + PENSION_CONTROLS[cfg["pension_control"]])


def combine(values, variances):
    c = rubin_scalar(values, variances)
    return c.b, c.se


def run_python():
    search = __import__("10_lambda_search")
    cfg = load_profile("main")
    pension = cfg["pension_control"]
    df, grids, cols = search.load_with_experience(cfg, python_experience=True, outcomes=["stock_participation"])
    names = thesis_design(df[(df.implicate == 1)], pension)[1]         # pooled names; subsamples drop year terms
    out, per = [], {}

    def add(table, sample, item, stat, lam, est, se):
        out.append({"table": table, "sample": sample, "item": item, "stat": stat, "lambda": lam, "est": est, "se": se})

    for item in ("common", "own"):
        for s in PERIODS:
            lam = chosen_lambda(cfg, "participation", "pooled" if item == "common" else s)
            A = cols["power"][lambda_index(lam, cfg)]
            mask = sample_mask(df, s, cfg)
            fits = fit_implicates(df, mask, [A], pension=pension, ame=True, keep_cov=True)
            sub = thesis_design(df[(df.implicate == 1) & mask], pension)[1]
            jc = 1 + sub.index(STABLE)
            ratio, ratio_var = [], []
            for f in fits:
                b1, b2 = f.all_coef[0], f.all_coef[jc]
                g = np.array([1 / b2, -b1 / b2 ** 2])
                V = f.all_cov[np.ix_([0, jc], [0, jc])]
                ratio.append(b1 / b2)
                ratio_var.append(float(g @ V @ g))
            lpm = fit_implicates(df, mask, [A], pension=pension, model="ols")
            per[(item, s)] = {"b": ([f.coef[0] for f in fits], [f.cov[0, 0] for f in fits]),
                              "ame": ([f.ame for f in fits], [f.ame_var for f in fits]),
                              "ratio_college": (ratio, ratio_var),
                              "lpm": ([f.coef[0] for f in lpm], [f.cov[0, 0] for f in lpm])}
            for stat, (v, var) in per[(item, s)].items():
                add("probit", s, item, stat, lam, *combine(v, var))
            if item == "common":
                for c in shown_controls(cfg):
                    j = 1 + sub.index(c)
                    add("controls", s, item, c, lam, *combine([f.all_coef[j] for f in fits], [f.all_cov[j, j] for f in fits]))
        for stat in ("b", "ame", "ratio_college", "lpm"):
            (v0, var0), (v1, var1) = per[(item, "pre")][stat], per[(item, "post")][stat]
            add("probit", "diff", item, stat, np.nan, *combine(np.subtract(v1, v0), np.add(var1, var0)))
        print(f"{item}: done", flush=True)

    # One pooled model: the experienced return, its interaction with the post-2008 period, and the scale
    lam = chosen_lambda(cfg, "participation", "pooled")
    A = cols["power"][lambda_index(lam, cfg)]
    res = {k: ([], []) for k in ("b_probit", "d_probit", "b_het", "d_het", "lnsigma")}
    ll = {"ll_probit": [], "ll_het": []}
    for m in IMPLICATES:
        d = df[df.implicate == m]
        post = (d.year >= cfg["post_start"]).to_numpy(float)
        Xb, _, rows = thesis_design(d, pension)
        assert rows.all()
        a = d[A].to_numpy(float)
        X = np.column_stack([a, a * post, Xb])
        y, w = d.stock_participation.to_numpy(float), d.w.to_numpy(float)
        p = fit_probit(y, X, w, robust=True)
        h = fit_hetprobit(y, X, post, w, start=np.append(p.coef, 0.0))
        if not (p.converged and h.converged):
            raise RuntimeError(f"pooled scale model did not converge (implicate {m})")
        for key, fit, j in (("b_probit", p, 0), ("d_probit", p, 1), ("b_het", h, 0), ("d_het", h, 1), ("lnsigma", h, -1)):
            res[key][0].append(fit.coef[j])
            res[key][1].append(fit.cov[j, j])
        ll["ll_probit"].append(p.loglik)
        ll["ll_het"].append(h.loglik)
    for key, (v, var) in res.items():
        add("hetprobit", "pooled", "common", key, lam, *combine(v, var))
    for key, v in ll.items():
        add("hetprobit", "pooled", "common", key, lam, float(np.mean(v)), np.nan)
    out_df = pd.DataFrame(out, columns=COLUMNS)
    out_df.to_csv(TABLES / "probit_scale_python.csv", index=False, float_format="%.10g")
    print(out_df.to_string(index=False, float_format=lambda x: f"{x:.4f}"))
    assert set(names) >= set(shown_controls(cfg))


def run_compare():
    compare_tables(TABLES / "probit_scale.csv", TABLES / "probit_scale_python.csv", KEYS)


def run_table():
    cfg = load_profile("main")
    t = pd.read_csv(TABLES / "probit_scale.csv").set_index(KEYS)
    est = lambda r: f"{r.est:.3f} ({r.se:.3f})"
    stat_label = {"b": "Probit coefficient", "ame": "Average marginal effect", "ratio_college": "Ratio to the college coefficient",
                  "lpm": "Linear probability model"}
    out = ["<!-- Written by code/02_analysis/16_probit_scale.py from output/tables/probit_scale.csv (Stata). Do not edit by hand. -->", "",
           f"Participation, main specification (`{cfg['pension_control']}`). Five implicates, Rubin's rules, robust "
           "standard errors; marginal effects and ratios by the delta method within each implicate. \"Common lambda\": "
           "both periods at the lambda chosen on the pooled sample, so that the experienced return is in the same "
           "units; \"own lambda\": each period at the lambda it chooses. The difference is after 2008 less before "
           "2008; the two samples are independent.", "",
           "| Measure of the experience effect | Lambda | Before 2008 | After 2008 | Difference | t |", "| --- | --- | --- | --- | --- | --- |"]
    for item in ("common", "own"):
        for stat, lab in stat_label.items():
            a, b, d = (t.loc[("probit", s, item, stat)] for s in ("pre", "post", "diff"))
            lams = f"{a['lambda']:.1f}" if item == "common" else f"{a['lambda']:.1f} and {b['lambda']:.1f}"
            out.append(f"| {lab} | {lams} ({item}) | {est(a)} | {est(b)} | {est(d)} | {d.est / d.se:.2f} |")
    out += ["", "**Coefficients on the controls, common lambda.** Under a pure change of scale every ratio in the last "
            "column would be the same number.", "", "| Control | Before 2008 | After 2008 | After / before |", "| --- | --- | --- | --- |"]
    for c in shown_controls(cfg):
        a, b = t.loc[("controls", "pre", "common", c)], t.loc[("controls", "post", "common", c)]
        out.append(f"| `{c}` | {est(a)} | {est(b)} | {b.est / a.est:.2f} |")
    h = lambda s: t.loc[("hetprobit", "pooled", "common", s)]
    out += ["", f"**Pooled model, lambda {h('b_het')['lambda']:.1f}:** experienced return, its interaction with the post-2008 "
            "period, and an error standard deviation of exp(omega) after 2008 (1 before).", "",
            "| Model | Experienced return | x post-2008 | omega (log of the post-2008 error s.d.) | Log-likelihood, mean of five |",
            "| --- | --- | --- | --- | --- |",
            f"| Probit | {est(h('b_probit'))} | {est(h('d_probit'))} | 0 (fixed) | {h('ll_probit').est:.2f} |",
            f"| Heteroskedastic probit | {est(h('b_het'))} | {est(h('d_het'))} | {est(h('lnsigma'))} | {h('ll_het').est:.2f} |"]
    (TABLES / "probit_scale.md").write_text("\n".join(out) + "\n")
    print("\n".join(out))


if __name__ == "__main__":
    mode = sys.argv[1] if len(sys.argv) == 2 else ""
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    {"python": run_python, "compare": run_compare, "table": run_table}.get(mode, lambda: sys.exit(__doc__))()
