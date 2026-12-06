* scf_use (code/lib/scf.do) reads the same variables from files that spell them in lower case, in upper case, and
* with the 1989 identifiers xx1 and x1. Run by run_all.do after the libraries are loaded.
set varabbrev off
tempfile lower upper old1989 old1989_upper
clear
set obs 3
gen int yy1 = _n
gen int y1 = 10*_n + 1
gen double x3014 = _n + 0.5
save `lower'
rename *, upper
save `upper'
use `lower', clear
rename (yy1 y1) (xx1 x1)
save `old1989'
rename *, upper
save `old1989_upper'
foreach f in lower upper old1989 old1989_upper {
    scf_use yy1 y1 x3014 using "``f''"
    confirm variable yy1 y1 x3014
    assert c(k) == 3 & _N == 3
    assert yy1 == _n & y1 == 10*_n + 1 & x3014 == _n + 0.5
}
capture scf_use yy1 y1 x9999 using "`lower'"
assert _rc == 111
display as result "scf_use: lower, upper and 1989 spellings read alike"
