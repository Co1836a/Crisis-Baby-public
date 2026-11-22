<!-- Written by code/02_analysis/18_bootstrap.py from output/tables/bootstrap.csv (Stata). Do not edit by hand. -->

1000 bootstrap draws: households resampled within each wave, the five implicates together, the lambda search redone in every draw (Step 1.3 rule). Participation probit, main specification. Coefficient = mean of the five implicates. Percentile intervals (Stata's definition). "Fixed lambda": the lambda the full sample chooses; "searched": the lambda each draw chooses, so the interval includes the uncertainty about lambda. The replicate s.e. (Fed's replicate weights, fixed lambda) is shown for comparison.

| Sample | Replicate s.e. | Bootstrap s.d., fixed lambda | 95% interval, fixed lambda | 95% interval, lambda searched | Lambda chosen: median (95% range) | Share of draws with lambda < 0 |
| --- | --- | --- | --- | --- | --- | --- |
| Pooled | 1.610 | 1.608 | 4.74 to 11.07 | 4.68 to 11.42 | 1.1 (0.7 to 1.5) | 0.01 |
| Before 2008 | 2.256 | 2.389 | 5.34 to 14.91 | 5.52 to 14.97 | 1.2 (0.7 to 1.7) | 0.00 |
| After 2008 | 3.402 | 4.217 | 0.21 to 17.10 | -24.58 to 19.77 | 1.8 (-1.0 to 3.0) | 0.17 |

| After minus before 2008 | s.d. | 95% interval | Share of draws below 0 |
| --- | --- | --- | --- |
| At one common lambda | 10.488 | -30.52 to 10.62 | 0.86 |
| Each period at the lambda it chooses in the draw | 13.115 | -35.72 to 10.32 | 0.67 |
