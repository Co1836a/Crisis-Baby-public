# Coding sample: experience effects with multiple imputation and replicate weights

An excerpt of the replication package of *Depression Babies After the Great Recession* (Hanbing Chen, 2026), in
two files that run on their own:

| File | Lines | What it is |
| --- | --- | --- |
| `experience_effects.py` | 328 | The core of the estimation: experienced returns on a grid of the weighting parameter lambda, a weighted probit by Newton's method with warm starts, the search for lambda over five implicates and the set of lambda the data allow, Rubin's rules (one coefficient, and the D1 test of several), and standard errors from replicate weights. `estimate()` chains them for one sample. |
| `example.py` | 135 | Simulated data with a known lambda and coefficient, built like the SCF waves of the paper: eleven survey years, five implicates of an imputed control, survey weights and replicate weights. No SCF files are needed. |

Run it with Python 3.10 or later and numpy, scipy and pandas:

    python example.py              # the default design, a few seconds
    python example.py --seed 7     # another draw
    python example.py --repeat 100 # 100 draws: how often the lambda set and the interval of the coefficient
                                   # contain the true values (several minutes)

What it shows. In the default draw the chosen lambda is close to the true 1.3 and the coefficient's interval
contains the true 10. Two points of the paper can be seen directly: the coefficient on the experienced return
changes with lambda (it is in different units at different lambdas), and the interval for the coefficient holds
lambda at its chosen value, so where lambda is poorly determined it is too short; the paper therefore adds a
bootstrap that repeats the search for lambda in every draw (not part of the excerpt).

Each function is a copy of the package's own (`code/lib/experience.py`, `probit.py`, `lambda_grid.py`,
`rubin.py`, `replicate.py`, and the choice of lambda of `code/02_analysis/10_lambda_search.py` and
`13_lambda_rule.py`), shortened where the package does more (parallel processes, other estimators).
`tests/test_coding_sample.py` checks that every function here returns exactly what the package's version returns,
and that the example recovers the true values.
