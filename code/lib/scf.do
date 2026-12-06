* Reading the Fed's SCF files whatever the case of their variable names. Loaded by run_all.do after config/config.do.
*
*   scf_use <variables> using <file>
*     Loads the named variables, given in lower case with the identifiers as yy1 (household) and y1 (implicate),
*     from an SCF file in which the names may be lower or upper case, and in which the 1989 files name the
*     identifiers xx1 and x1 (XX1, X1). The variables come back in lower case, with the identifiers as yy1 and y1.
*     The variables must include yy1 and y1. Error 111 if no spelling matches (601 if the file is missing).
*     Tested in tests/stata/test_scf_use.do.
set varabbrev off
capture program drop scf_use
program define scf_use
    syntax anything(name=vars) using/
    local alt : subinstr local vars "yy1" "xx1", word all
    local alt : subinstr local alt  "y1"  "x1",  word all
    local upper_vars = upper("`vars'")
    local upper_alt  = upper("`alt'")
    local rc = 111
    foreach spelling in vars upper_vars alt upper_alt {
        capture use ``spelling'' using "`using'", clear
        local rc = _rc
        if `rc' == 0 continue, break
    }
    if `rc' {
        display as error "scf_use: `using' has none of the spellings of: `vars'"
        exit `rc'
    }
    capture rename *, lower
    capture rename xx1 yy1
    capture rename x1 y1
    confirm variable yy1 y1
end
