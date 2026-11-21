"""
Step 0.4, confirmation: the thesis LR statistic (162.01, Section 5.3) on the Stata-built analysis file.

On 19 Nov the LR was reproduced from the thesis dataset in the archive. Here it is recomputed from
data/derived/scf_analysis.dta (built by run_all.do) with code/lib/probit.py, which reproduces Stata's probit
log-likelihood to every printed digit (tests/test_probit.py). Implicate 1; pre-2008 at lambda 1.2,
post-2008 at lambda 0.0; pooled at lambda 0.6 (an earlier optimum) and 1.0. The lambda values are the
thesis's, not parameters of this project, so they are fixed here.

Run from the project root:   python code/00_audit/step0_4_lr_check.py
"""
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "code" / "lib"))

import numpy as np                                            # noqa: E402

from analysis_data import load_analysis, thesis_design        # noqa: E402
from config import load_profile                               # noqa: E402
from experience import lambda_index                           # noqa: E402
from probit import fit_probit                                 # noqa: E402

THESIS_LAMBDAS = {"pooled": (0.6, 1.0), "pre2008": 1.2, "post2008": 0.0}

if __name__ == "__main__":
    cfg = load_profile("thesis")          # the LR of the thesis is a statement about the thesis settings
    lams = sorted({0.6, 1.0, 1.2, 0.0})
    df = load_analysis([f"A_{lambda_index(l, cfg)}" for l in lams], cfg["educ_coding"],
                       path=cfg["derived"] / "scf_analysis.dta")
    d1 = df[df.implicate == 1]

    def loglik(mask, lam, weighted):
        d = d1[mask]
        Xb, _, _ = thesis_design(d)
        X = np.column_stack([d[f"A_{lambda_index(lam, cfg)}"].to_numpy(float), Xb])
        w = d.wgt.to_numpy(float) if weighted else np.ones(len(d))
        return fit_probit(d.stock_participation.to_numpy(float), X, w).loglik

    print(f"Settings: vintage={cfg['extract_vintage']} educ={cfg['educ_coding']} deflation={cfg['deflation']} "
          f"timing={cfg['return_timing']}. Implicate 1. Thesis LR: 162.01")
    pre, post = d1.year <= 2007, d1.year >= 2010
    for weighted in (False, True):
        for lam_pooled in THESIS_LAMBDAS["pooled"]:
            lr = -2 * (loglik(d1.year > 0, lam_pooled, weighted) - loglik(pre, 1.2, weighted) - loglik(post, 0.0, weighted))
            note = f"   = {lr / d1.wgt.mean():.2f} with weights rescaled to mean one" if weighted else ""
            print(f"  weights={'population' if weighted else 'none':10s} pooled lambda={lam_pooled}: LR = {lr:14,.2f}{note}")
