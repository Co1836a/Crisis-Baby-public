* lambda_index <lambda>
*   Finds a value of lambda on the grid of config/config.do (lambda_min + j*lambda_step, j = 0, ..., lambda_n-1).
*   Returns r(j), the grid position, and r(A), the name of the experienced-return column A_j in
*   experience_lookup.dta. Stops with error 198 if the value is not on the grid.
*   Scripts name lambda by value and call this, so widening or shifting the grid cannot silently
*   change which lambda a table uses.
set varabbrev off
capture program drop lambda_index
program define lambda_index, rclass
    args lambda
    if real("`lambda'") >= . {
        display as error "lambda_index needs a number, got: `lambda'"
        exit 198
    }
    local j = round((`lambda' - ($lambda_min))/$lambda_step)
    if `j' < 0 | `j' > $lambda_n - 1 | abs(($lambda_min) + `j'*$lambda_step - (`lambda')) > 1e-8 {
        display as error "lambda `lambda' is not on the grid $lambda_min + j*$lambda_step, j = 0, ..., " $lambda_n - 1
        exit 198
    }
    return scalar j = `j'
    return local A "A_`j'"
end
