* lambda_index (code/lib/lambda.do) finds lambda by value on the thesis grid and on the wider Step 1.3 grid,
* and refuses values that are off the grid. Run by run_all.do.
set varabbrev off
local saved_min  "$lambda_min"
local saved_step "$lambda_step"
local saved_n    "$lambda_n"

* Thesis grid: 0, 0.1, ..., 5
global lambda_min  0
global lambda_step 0.1
global lambda_n    51
lambda_index 1.2
assert r(j) == 12 & "`r(A)'" == "A_12"
lambda_index 0.0
assert r(j) == 0
lambda_index 5
assert r(j) == 50
capture noisily lambda_index 5.1
assert _rc == 198
capture noisily lambda_index 1.25
assert _rc == 198

* Step 1.3 grid: -1, -0.9, ..., 5. The same values of lambda sit ten columns further along.
global lambda_min  -1
global lambda_n    61
lambda_index 1.2
assert r(j) == 22 & "`r(A)'" == "A_22"
lambda_index -1
assert r(j) == 0
lambda_index 0
assert r(j) == 10
lambda_index 5
assert r(j) == 60
capture noisily lambda_index -1.1
assert _rc == 198
capture noisily lambda_index abc
assert _rc == 198

global lambda_min  `saved_min'
global lambda_step `saved_step'
global lambda_n    `saved_n'
display as result "LAMBDA INDEX TEST: PASS"
