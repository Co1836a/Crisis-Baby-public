* Annual real stock returns and January CPI from Shiller's monthly file.
* In:  data/raw/shiller/Shiller.xls (sheet "Data": column A date as yyyy.mm, E CPI, J real total return price)
* Out: data/derived/returns_annual.dta, one row per year:
*        real_return  January of year-1 to January of year (so the row labelled y is calendar year y-1)
*        ret_pos, ret_neg  the same return split into gains and losses
*        cpi          January CPI
set varabbrev off

import excel using "$root/data/raw/shiller/Shiller.xls", sheet("Data") cellrange(A9) clear
keep A E J
foreach v in A E J {
    capture confirm numeric variable `v'
    if _rc destring `v', replace force
}
rename (A E J) (date cpi rtr_price)
drop if missing(date) | missing(rtr_price)

gen int year  = floor(date)
gen int month = round((date - year)*100)
keep if month == 1
isid year
tsset year

gen double real_return = rtr_price/L.rtr_price - 1
gen double ret_pos = max(real_return, 0) if !missing(real_return)
gen double ret_neg = min(real_return, 0) if !missing(real_return)

keep year cpi real_return ret_pos ret_neg
label variable real_return "Real total return, January of year-1 to January of year"
label variable cpi         "CPI, January"
compress
save "$derived/returns_annual.dta", replace
