"""Runs experience_effects.py on simulated data where the answer is known. No SCF files are needed.

    python example.py                 the default design (about a minute)
    python example.py --seed 7        another draw of the same design
    python example.py --small         a smaller design (seconds), as used by the tests
    python example.py --repeat 100    100 draws (seeds seed, seed+1, ...): how often the lambda set and the 95%
                                      interval of the coefficient contain the true values (about 7 minutes)

The simulation mimics the structure of the SCF waves that the paper uses, and nothing else:
  - annual real stock returns from 1871 on, drawn independently (mean 7%, s.d. 18%), so that households of
    different ages in different survey years have lived through different histories;
  - survey years 1989 to 2019, every three years; household heads aged 25 to 75;
  - participation is a probit in the experienced return at a true lambda and a true coefficient, a smooth age
    profile, year effects and log income;
  - income is missing for a quarter of the households and imputed five times, with imputation noise, so the
    five implicates differ and Rubin's rules have something to combine;
  - survey weights, and replicate weights built the way the SCF's are: in each replicate, households are drawn
    with replacement within each survey year, and the weight is the survey weight times the number of draws.

The design is deliberately favourable (many waves, independent returns): it checks that the code recovers a
known lambda and coefficient, not how well the SCF can identify them.
"""
import argparse
import time

import numpy as np
import pandas as pd

from experience_effects import estimate, experience_table

TRUE_LAMBDA, TRUE_BETA = 1.3, 10.0     # lambda: Malmendier and Nagel's estimate for participation
GRID = np.round(np.arange(-1.0, 5.0 + 1e-9, 0.1), 10)


def simulate(seed, households_per_wave, waves, replicates, implicates=5):
    rng = np.random.default_rng(seed)
    years = np.arange(1871, max(waves))
    returns = pd.Series(rng.normal(0.07, 0.18, len(years)), index=years)
    ages = np.arange(25, 76)

    year = np.repeat(waves, households_per_wave)
    age = rng.integers(25, 76, len(year))
    n = len(year)

    # experienced returns on the grid, merged by survey year and age (the package's lookup file)
    lookup = experience_table(returns, waves, ages, GRID).set_index(["year", "age"])
    A = lookup.loc[list(zip(year, age))].to_numpy()
    j_true = int(np.argmin(np.abs(GRID - TRUE_LAMBDA)))

    # the outcome
    income = rng.normal(11.0, 0.8, n)
    year_effect = dict(zip(waves, rng.normal(0.0, 0.15, len(waves))))
    centred = (age - 50) / 10
    index = (TRUE_BETA * (A[:, j_true] - A[:, j_true].mean()) + 0.25 * centred - 0.05 * centred ** 2
             + 0.5 * (income - 11.0) + np.array([year_effect[t] for t in year]))
    y = (index + rng.normal(size=n) > 0).astype(float)

    # five implicates: a quarter of the incomes are imputed with noise
    missing = rng.random(n) < 0.25
    dummies = lambda values: (values[:, None] == np.unique(values)[None, :]).astype(float)  # noqa: E731
    base = np.column_stack([dummies(year), centred, centred ** 2])           # year effects (no constant)
    X_by_implicate = []
    for _ in range(implicates):
        imputed = np.where(missing, income + rng.normal(0.0, 0.6, n), income)
        X_by_implicate.append(np.column_stack([base, imputed - 11.0]))

    # survey weights and replicate weights (households drawn with replacement within each survey year)
    w = np.exp(rng.normal(0.0, 0.5, n))
    W_rep = np.empty((n, replicates), dtype=np.float32)
    for t in waves:
        rows = np.flatnonzero(year == t)
        counts = rng.multinomial(len(rows), np.full(len(rows), 1 / len(rows)), size=replicates).T
        W_rep[rows] = w[rows, None] * counts
    return y, A, X_by_implicate, w, W_rep


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--seed", type=int, default=20261121)
    parser.add_argument("--small", action="store_true")
    parser.add_argument("--repeat", type=int, default=0)
    args = parser.parse_args()
    if args.repeat:
        return repeat(args)
    waves = np.arange(1989, 2020, 3)
    size = dict(households_per_wave=400, replicates=50) if args.small else dict(households_per_wave=1500,
                                                                                    replicates=200)
    t0 = time.time()
    y, A, X_by_implicate, w, W_rep = simulate(args.seed, waves=waves, **size)
    est = estimate(y, A, X_by_implicate, w, W_rep, GRID)

    pieces = "; ".join(f"{a:.1f} to {b:.1f}" if b > a else f"{a:.1f}" for a, b in est.lambda_set)
    inside = any(a - 1e-9 <= TRUE_LAMBDA <= b + 1e-9 for a, b in est.lambda_set)
    lo, hi = est.interval_rep
    j = int(np.argmin(np.abs(GRID - est.lambda_chosen)))
    print(f"Simulated: {len(y):,} households in {len(waves)} survey years, 5 implicates, "
          f"{W_rep.shape[1]} replicate weights (seed {args.seed})")
    print(f"lambda   true {TRUE_LAMBDA:.1f}   chosen {est.lambda_chosen:.1f}   within {pieces}"
          f"   (true value inside: {'yes' if inside else 'no'})")
    print(f"beta     true {TRUE_BETA:.1f}  estimate {est.beta:.3f}")
    print(f"         standard error: Rubin, robust within implicates {est.se_model:.3f}; replicate weights "
          f"{est.se_rep:.3f}")
    print(f"         95% interval (replicate s.e., lambda fixed) {lo:.2f} to {hi:.2f}"
          f"   (true value inside: {'yes' if lo <= TRUE_BETA <= hi else 'no'})")
    print(f"         coefficient on A at lambda 0 and 5: {est.beta_profile[:, 0].mean():.2f} and "
          f"{est.beta_profile[:, -1].mean():.2f}: coefficients at different lambda are in different units")
    print(f"log-likelihood gap between the chosen lambda and lambda 0, mean of five implicates: "
          f"{est.loglik.mean(axis=0)[j] - est.loglik.mean(axis=0)[int(np.argmin(np.abs(GRID)))]:.2f}")
    print(f"{time.time() - t0:.0f} seconds")
    return est


def repeat(args):
    """The same design over many seeds. The interval for beta holds lambda at its chosen value, so it should
    cover the true beta less often than 95 per cent when lambda is poorly determined: the reason the paper adds a
    bootstrap that repeats the search."""
    waves = np.arange(1989, 2020, 3)
    size = dict(households_per_wave=400, replicates=50) if args.small else dict(households_per_wave=1500,
                                                                                    replicates=200)
    rows = []
    for seed in range(args.seed, args.seed + args.repeat):
        est = estimate(*simulate(seed, waves=waves, **size), GRID)
        lo, hi = est.interval_rep
        rows.append((seed, est.lambda_chosen, any(a - 1e-9 <= TRUE_LAMBDA <= b + 1e-9 for a, b in est.lambda_set),
                     est.beta, lo <= TRUE_BETA <= hi))
        print(f"seed {seed}: lambda {est.lambda_chosen:.1f}, beta {est.beta:.2f} ({lo:.2f} to {hi:.2f})", flush=True)
    d = pd.DataFrame(rows, columns=["seed", "lam", "lam_inside", "beta", "beta_inside"])
    print(f"\n{len(d)} draws. lambda: median {d.lam.median():.1f}, true value inside the set in "
          f"{100 * d.lam_inside.mean():.0f}% of draws. beta: mean {d.beta.mean():.2f} (true {TRUE_BETA:.1f}), "
          f"true value inside the 95% interval (lambda fixed) in {100 * d.beta_inside.mean():.0f}% of draws.")
    return d


if __name__ == "__main__":
    main()
