"""Every figure of the paper: paper/figures/<name>.pdf.

    python code/03_output/paper_figures.py             all figures
    python code/03_output/paper_figures.py <name> ...  only the named ones

Nothing is estimated here: the figures draw numbers that are already in output/tables.

    loglik_pooled          thesis Figure 3    log-likelihood of the pooled participation probit by lambda
    beta_outcomes          thesis Figure 4    coefficient by lambda, the three outcomes (one panel each)
    loglik_periods         thesis Figure 5    log-likelihood by lambda before and after 2008, on the raw scale
    beta_periods           thesis Figure 6    coefficient by lambda before and after 2008
    loglik_risky_share     thesis Figure A1   (the thesis drew R2; the log-likelihood is what the search stores)
    loglik_risk_tolerance  thesis Figure A2
    old_young              thesis Figure 1    old minus young: experienced return against participation, by wave
    experience_by_wave     thesis Figure 2    mean experienced return by wave
    old_young_periods      thesis Figure 7    Figure 1 in two panels, before and after 2008, at one lambda
The last three need output/tables/summary.csv (code/02_analysis/21_summary.do).

Log-likelihoods are the mean over the five implicates on weights that average one, drawn as the distance below
the best grid point, in log points; the horizontal line at 1.92 bounds the rough 95% set of lambda. Two series
are told apart by colour, line style and a label at the line, so the figures also read in black and white.
Axis labels are short; the captions in the paper say what "old" and "young" are (macros oldAbove, youngUpTo).
"""
import sys
from pathlib import Path

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt  # noqa: E402
import numpy as np               # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(Path(__file__).resolve().parent))

from lookup import CFG, CUTOFF, TABLES, L, chosen, profile  # noqa: E402

OUT = ROOT / "paper" / "figures"
BLUE, ORANGE = "#257de0", "#f47230"          # first two slots of a palette checked for colour-blind separation
INK, MUTED, GRID = "#191919", "#666666", "#e6e6e6"
PERIODS = (("pre", "Before 2008", BLUE, "-"), ("post", "After 2008", ORANGE, (0, (5, 2))))

plt.rcParams.update({
    "font.family": "serif", "font.size": 9, "axes.labelsize": 9, "xtick.labelsize": 8, "ytick.labelsize": 8,
    "axes.edgecolor": MUTED, "axes.labelcolor": INK, "xtick.color": MUTED, "ytick.color": MUTED,
    "axes.spines.top": False, "axes.spines.right": False, "axes.linewidth": 0.6,
    "axes.grid": True, "grid.color": GRID, "grid.linewidth": 0.5, "axes.axisbelow": True,
    "lines.linewidth": 1.6, "legend.frameon": False, "legend.fontsize": 8, "pdf.fonttype": 42,
})
LAMBDA = "$\\lambda$ (weight on recent years)"


def gap(outcome, sample):
    """lambda grid and the log-likelihood below its best value (mean of five implicates, log points)."""
    d = profile(outcome, sample)
    ll = d.ll_sum5.to_numpy() / 5
    return d.param.to_numpy(), ll - ll.max(), d.beta_mean5.to_numpy()


def save(fig, name):
    OUT.mkdir(parents=True, exist_ok=True)
    fig.savefig(OUT / f"{name}.pdf", bbox_inches="tight", metadata={"CreationDate": None, "ModDate": None})
    plt.close(fig)
    print(f"paper/figures/{name}.pdf")


def cutoff_line(ax, below=False):
    """The line 1.92 log points below the best, labelled at the right (above the line, or below it)."""
    ax.axhline(-CUTOFF, color=MUTED, linewidth=0.7, linestyle=(0, (1, 2)))
    ax.annotate(f"{CUTOFF} below the best", xy=(1, -CUTOFF), xycoords=("axes fraction", "data"),
                xytext=(-2, -2 if below else 2), textcoords="offset points", ha="right",
                va="top" if below else "bottom", fontsize=7, color=MUTED)


def mark_choice(ax, lam, y, color, text=None):
    ax.plot([lam], [y], marker="o", markersize=5, color=color, markeredgecolor="white", markeredgewidth=1, zorder=5)
    if text:
        ax.annotate(text, xy=(lam, y), xytext=(0, 6), textcoords="offset points", ha="center", fontsize=8, color=INK)


def loglik_single(outcome, name, floor=None):
    lam, ll, _ = gap(outcome, "pooled")
    best = chosen(outcome, "pooled").values()[0]
    fig, ax = plt.subplots(figsize=(5.2, 3.1))
    ax.plot(lam, ll, color=BLUE)
    cutoff_line(ax)
    mark_choice(ax, best, 0.0, BLUE, f"$\\lambda = {best:.1f}$")
    ax.set_xlabel(LAMBDA)
    ax.set_ylabel("Log points below the best")
    if floor is not None:
        ax.set_ylim(max(floor, ll.min() * 1.05), -floor * 0.06)
    save(fig, name)


def loglik_pooled():
    loglik_single("participation", "loglik_pooled")


def loglik_risky_share():
    loglik_single("risky_share", "loglik_risky_share")


def loglik_risk_tolerance():
    loglik_single("risk_tolerance", "loglik_risk_tolerance")


def beta_outcomes():
    panels = (("participation", "Participation (probit)"), ("risky_share", "Risky share, participants (OLS)"),
              ("risk_tolerance", "Risk tolerance (ordered probit)"))
    fig, axes = plt.subplots(1, 3, figsize=(7.0, 2.5))
    for ax, (outcome, title) in zip(axes, panels):
        lam, _, beta = gap(outcome, "pooled")
        best = chosen(outcome, "pooled").values()[0]
        ax.plot(lam, beta, color=BLUE)
        ax.axhline(0, color=MUTED, linewidth=0.6)
        mark_choice(ax, best, float(beta[np.isclose(lam, best)][0]), BLUE)
        ax.set_title(title, fontsize=9, color=INK, loc="left")
        ax.set_xlabel("$\\lambda$")
    axes[0].set_ylabel("Coefficient")
    fig.tight_layout(w_pad=1.2)
    save(fig, "beta_outcomes")


def two_periods(column, ylabel, name, labels):
    """Both periods on one axis. `labels`: for each period, the lambda at which its name is written and the
    offset of the text from the line, in points."""
    fig, ax = plt.subplots(figsize=(5.2, 3.1))
    for sample, label, color, style in PERIODS:
        lam, ll, beta = gap("participation", sample)
        y = ll if column == "ll" else beta
        best = chosen("participation", sample).values()[0]
        ax.plot(lam, y, color=color, linestyle=style, label=label)
        mark_choice(ax, best, float(y[np.isclose(lam, best)][0]), color)
        at, offset = labels[sample]
        k = int(np.argmin(np.abs(lam - at)))
        ax.annotate(label, xy=(lam[k], y[k]), xytext=offset, textcoords="offset points", fontsize=8, color=INK)
    if column == "ll":
        cutoff_line(ax, below=True)
        ax.set_ylim(-12, 0.8)
    else:
        ax.axhline(0, color=MUTED, linewidth=0.6)
    ax.set_xlabel(LAMBDA)
    ax.set_ylabel(ylabel)
    ax.legend(loc="lower right" if column == "ll" else "lower left")
    save(fig, name)


def loglik_periods():
    two_periods("ll", "Log points below each period's best", "loglik_periods",
                {"pre": (2.0, (6, 0)), "post": (3.2, (0, 6))})


def beta_periods():
    two_periods("beta", "Coefficient on the experienced return", "beta_periods",
                {"pre": (2.6, (-52, -12)), "post": (2.6, (8, 4))})


# ---- figures from summary.csv -----------------------------------------------------------------------------

def wave_series(variable, stat):
    return np.array([L("summary.csv", "value", scale=100, table="wave", sample=str(w), variable=variable, stat=stat).values()[0]
                     for w in CFG["waves"]])


def gap_labels():
    return ("Experienced return, old minus young (points)", "Participation, old minus young (points)")


def scatter_waves(ax, x, y, waves, color, marker="o"):
    """One marker per wave, labelled with its year. A label takes the first of six places around its marker
    that touches neither a label already placed nor another marker."""
    ax.scatter(x, y, s=22, color=color, marker=marker, edgecolor="white", linewidth=0.8, zorder=4)
    ax.axhline(0, color=MUTED, linewidth=0.6)
    ax.axvline(0, color=MUTED, linewidth=0.6)
    ax.figure.canvas.draw()
    points = ax.transData.transform(np.column_stack([x, y])) * 72 / ax.figure.dpi      # in points
    width, height, taken = 19.0, 8.0, []
    places = [(4, 3), (4, -10), (-width - 4, 3), (-width - 4, -10), (-width / 2, 7), (-width / 2, -15)]
    for (px, py), w in zip(points, waves):
        for dx, dy in places:
            box = (px + dx, py + dy, px + dx + width, py + dy + height)
            hits_label = any(box[0] < b[2] and b[0] < box[2] and box[1] < b[3] and b[1] < box[3] for b in taken)
            hits_marker = any(box[0] - 3 < qx < box[2] + 3 and box[1] - 3 < qy < box[3] + 3
                              for qx, qy in points if (qx, qy) != (px, py))
            if not hits_label and not hits_marker:
                break
        taken.append(box)
        ax.annotate(str(w), xy=(ax.transData.inverted().transform((px * ax.figure.dpi / 72, py * ax.figure.dpi / 72))),
                    xytext=(dx, dy), textcoords="offset points", fontsize=7, color=INK)


def old_young():
    x, y = wave_series("experience", "old_minus_young"), wave_series("stock_participation", "old_minus_young")
    fig, ax = plt.subplots(figsize=(5.2, 3.4))
    xl, yl = gap_labels()
    ax.set_xlabel(xl)
    ax.set_ylabel(yl)
    ax.set_xlim(x.min() - 0.5, x.max() + 0.5)
    ax.set_ylim(y.min() - 2.5, y.max() + 2.5)
    scatter_waves(ax, x, y, CFG["waves"], BLUE)
    save(fig, "old_young")


def old_young_periods():
    x, y = wave_series("experience", "old_minus_young"), wave_series("stock_participation", "old_minus_young")
    waves = np.array(CFG["waves"])
    fig, axes = plt.subplots(1, 2, figsize=(7.0, 3.0), sharex=True, sharey=True)
    xl, yl = gap_labels()
    axes[0].set_ylabel(yl)
    axes[0].set_xlim(x.min() - 0.5, x.max() + 0.5)
    axes[0].set_ylim(y.min() - 2.5, y.max() + 2.5)
    for ax, (sample, label, _, _) in zip(axes, PERIODS):
        ax.set_title(label, fontsize=9, color=INK, loc="left")
        ax.set_xlabel(xl)
    fig.tight_layout(w_pad=1.0)
    for ax, (sample, _, color, _), marker in zip(axes, PERIODS, ("o", "s")):
        keep = (waves >= CFG["post_start"]) == (sample == "post")
        scatter_waves(ax, x[keep], y[keep], waves[keep], color, marker)
    save(fig, "old_young_periods")


def experience_by_wave():
    waves = np.array(CFG["waves"])
    y = wave_series("experience", "mean")
    fig, ax = plt.subplots(figsize=(5.2, 3.0))
    for sample, label, color, style in PERIODS:
        keep = (waves >= CFG["post_start"]) == (sample == "post")
        ax.plot(waves[keep], y[keep], color=color, linestyle=style, marker="o" if sample == "pre" else "s", markersize=4,
                markeredgecolor="white", markeredgewidth=0.8, label=label)
        top = int(np.argmax(y[keep]))
        ax.annotate(label, xy=(waves[keep][top], y[keep][top]), xytext=(0, 7), textcoords="offset points",
                    ha="right" if sample == "post" else "center", fontsize=8, color=INK)
    ax.set_xticks(waves)
    ax.set_xlabel("Survey wave")
    ax.set_ylabel("Mean experienced return (per cent)")
    ax.margins(x=0.06, y=0.15)
    ax.legend(loc="upper right")
    save(fig, "experience_by_wave")


FIGURES = {f.__name__: f for f in (loglik_pooled, beta_outcomes, loglik_periods, beta_periods, loglik_risky_share,
                                   loglik_risk_tolerance, old_young, experience_by_wave, old_young_periods)}
NEED_SUMMARY = {"old_young", "experience_by_wave", "old_young_periods"}

if __name__ == "__main__":
    names = sys.argv[1:] or list(FIGURES)
    unknown = [n for n in names if n not in FIGURES]
    if unknown:
        sys.exit(f"no such figure: {', '.join(unknown)}. Figures: {', '.join(FIGURES)}")
    have_summary = (TABLES / "summary.csv").exists()
    for n in names:
        if n in NEED_SUMMARY and not have_summary:
            print(f"paper/figures/{n}.pdf: not drawn, output/tables/summary.csv is missing (run_stata_summary.bat)")
            continue
        FIGURES[n]()
