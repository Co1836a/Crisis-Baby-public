"""Compare a table written by Stata with the same table computed in Python, row by row."""
import sys

import pandas as pd


def compare_tables(stata_path, python_path, keys, tol=1e-4, relative=(), rel_tol=1e-3):
    """Rows are matched on `keys`. Every other numeric column must agree to `tol` in absolute terms, or, for
    the columns in `relative` (quantities that can be very large), to `rel_tol` in relative terms. A value
    missing in one table must be missing in the other. Prints a one-line verdict and exits on a mismatch."""
    stata, python = pd.read_csv(stata_path), pd.read_csv(python_path)
    both = stata.merge(python, on=keys, how="outer", suffixes=("_stata", "_python"), indicator=True)
    if not (both._merge == "both").all():
        print(both[both._merge != "both"][keys + ["_merge"]].to_string(index=False))
        sys.exit(f"{stata_path.name}: Stata and Python do not have the same rows")
    worst = worst_rel = 0.0
    for col in [c for c in stata.columns if c not in keys]:
        a, b = both[f"{col}_stata"], both[f"{col}_python"]
        if not (a.isna() == b.isna()).all():
            sys.exit(f"{stata_path.name}: column {col} is missing in one language only")
        if col in relative:
            worst_rel = max(worst_rel, float(((a - b).abs() / b.abs()).max()))
        else:
            worst = max(worst, float((a - b).abs().max()))
    print(f"{stata_path.name}: {len(both)} rows. Largest absolute difference, Stata against Python: {worst:.2e}"
          + (f"; largest relative difference in {', '.join(relative)}: {worst_rel:.2e}" if relative else ""))
    if worst > tol or worst_rel > rel_tol:
        sys.exit("MISMATCH between Stata and Python")
    print("MATCH")
