* Household file: one row per household and implicate, all waves, sample restrictions applied.
* In:  data/raw/scf/<vintage>/rscfpYYYY.dta   summary extract (real dollars of the vintage)
*      data/raw/scf/full/pYYi6.dta            full public file, for X3014 (risk), X3822 (stock funds) and
*                                             X4135-X4138, X4735-X4738 (employer plans, head and spouse)
*      data/derived/returns_annual.dta        January CPI, used only by the thesis deflation
* Out: data/derived/scf_households.dta   (wgt_norm: the weight normalised once, on the pooled sample)
* Switches: extract_vintage, deflation, retirement_equity. Both education codings are kept and risk
*           tolerance is kept as asked (X3014); the analysis chooses the coding and the scale.
set varabbrev off


tempfile pooled cpi
use year cpi using "$derived/returns_annual.dta", clear
quietly summarize cpi if year == 2019, meanonly
local cpi_base = r(mean)
save `cpi'

local first = 1
foreach y of global waves {
    local yy = substr("`y'", 3, 2)

    * --- variables that the summary extract does not carry
    capture use yy1 y1 x3014 x3822 x4135 x4136 x4137 x4138 x4735 x4736 x4737 x4738 ///
        using "$root/data/raw/scf/full/p`yy'i6.dta", clear
    if _rc {
        use YY1 Y1 X3014 X3822 X4135 X4136 X4137 X4138 X4735 X4736 X4737 X4738 ///
            using "$root/data/raw/scf/full/p`yy'i6.dta", clear
        rename *, lower
    }
    tempfile full
    save `full'

    * --- summary extract
    use "$root/data/raw/scf/$extract_vintage/rscfp`y'.dta", clear
    capture rename *, lower
    capture rename x1 y1
    capture rename xx1 yy1
    capture confirm variable iinternet
    if _rc gen byte iinternet = .
    keep yy1 y1 wgt age married kids lf occat1 race educ edcl income networth liq fin ///
         equity stocks stmutf reteq thrift irakh dbplant iinternet
    merge 1:1 yy1 y1 using `full', assert(match) nogenerate
    gen int year = `y'
    merge m:1 year using `cpi', keep(match) nogenerate

    * --- dollar amounts
    * d: the thesis deflator, January CPI of 2019 over January CPI of the survey year (Shiller).
    * f: what the extract amounts are multiplied by. The extract is already in constant dollars, so the
    *    thesis deflation applies d a second time; single deflation leaves the extract as it is.
    local d = `cpi_base'/cpi[1]
    if      "$deflation" == "thesis" local f "`d'"
    else if "$deflation" == "single" local f "1"
    else {
        display as error "deflation must be thesis or single"
        exit 198
    }
    gen double real_income        = income   * `f'
    gen double real_networth      = networth * `f'
    gen double real_liq           = liq      * `f'
    gen double real_fin           = fin      * `f'
    gen double real_total_equity  = equity   * `f'

    * --- taxable and retirement equity
    if "$retirement_equity" == "thesis" {
        * Thesis: stock mutual funds from the full file (X3822, nominal, times d), and retirement equity
        * as what is left of total equity. Under single deflation the units are still mixed (extract
        * dollars and 2019 dollars); the reteq setting is what removes the problem.
        gen double real_taxable_equity    = stocks * `f' + x3822 * `d'
        gen double real_retirement_equity = max(real_total_equity - real_taxable_equity, 0)
    }
    else if "$retirement_equity" == "reteq" {
        * The Fed's own components: directly held stocks and stock mutual funds; equity in retirement accounts.
        gen double real_taxable_equity    = (stocks + stmutf) * `f'
        gen double real_retirement_equity = reteq * `f'
    }
    else {
        display as error "retirement_equity must be thesis or reteq"
        exit 198
    }
    drop cpi

    if `first' == 0 append using `pooled'
    save `pooled', replace
    local first = 0
}
sort year y1

* --- outcomes
gen byte stock_participation      = real_total_equity > 0
gen byte taxable_participation    = real_taxable_equity > 0
gen byte retirement_participation = real_retirement_equity > 0
gen double risky_share = min(real_total_equity/real_fin, 1) if real_fin > 0
gen byte risk_tolerance = x3014
label variable risk_tolerance "X3014 as asked: 1 substantial risk ... 4 no risk"

* --- controls
gen byte race_white    = race == 1
gen byte married_d     = married == 1
gen int  kids_sq       = kids^2
gen byte retired       = lf == 0
gen byte self_employed = occat1 == 2
gen byte has_db_pension = dbplant == 1 if !missing(dbplant)
gen byte has_dc_pension = thrift > 0   if !missing(thrift)

* Employer plans on the current main job (plan Step 1.5; docs/scf_codebook_check.md). Head: X4135 in a plan
* (1 yes, 5 no, 0 not working); asked only of those not in a plan: X4136 employer offers a plan, X4137
* eligible for it, X4138 will become eligible. Spouse or partner: X4735 to X4738. Households with no one
* at work are 0. X4138 is not used on its own: it is asked only when X4136 = 1.
gen byte plan_eligible = x4135 == 1 | x4137 == 1 | x4735 == 1 | x4737 == 1
gen byte plan_offered  = x4135 == 1 | x4136 == 1 | x4735 == 1 | x4736 == 1
label variable plan_eligible "Head or spouse in a plan on the current job, or eligible for the employer's plan"
label variable plan_offered  "Head or spouse in a plan on the current job, or the employer offers one"
assert plan_offered >= plan_eligible
gen double pct_liq_in_dc = min(real_retirement_equity/real_liq, 1) if real_liq > 0

* Education, both codings. EDUC is a category code (12 bachelor's, 13 master's, 14 doctorate),
* so the thesis coding is wrong; EDCL is 1 no high school, 2 high school, 3 some college, 4 degree.
gen byte educ_hs_thesis      = educ == 12
gen byte educ_somecol_thesis = educ == 13
gen byte educ_college_thesis = educ == 14
gen byte educ_hs_corrected      = edcl == 2
gen byte educ_somecol_corrected = edcl == 3
gen byte educ_college_corrected = edcl == 4

* --- sample: heads aged 25-75 with positive liquid assets (applied to each implicate, as in the thesis)
count
keep if inrange(age, $age_min, $age_max)
drop if real_liq <= 0
count

* --- winsorise income and liquid assets at the 1st and 99th weighted percentiles within wave, then logs
foreach v in real_income real_liq {
    foreach y of global waves {
        quietly summarize `v' if year == `y' [aw=wgt], detail
        local p1  = r(p1)
        local p99 = r(p99)
        quietly replace `v' = `p99' if `v' > `p99' & year == `y' & !missing(`v')
        quietly replace `v' = `p1'  if `v' < `p1'  & year == `y' & !missing(`v')
    }
}
gen double log_income = ln(real_income + 1)
gen double log_liq    = ln(real_liq + 1)

* --- weights normalised once (plan Steps 0.4 and 1.2): divided by their mean on the pooled sample of
* implicate 1, so that they average one there. The same numbers are used in every subsample and implicate,
* which keeps log-likelihoods comparable across samples. Coefficients do not depend on the scale.
quietly summarize wgt if mod(y1, 10) == 1, meanonly
gen double wgt_norm = wgt/r(mean)
label variable wgt_norm "SCF weight divided by its mean on the pooled sample, implicate 1"

drop x3014 x3822 x4135 x4136 x4137 x4138 x4735 x4736 x4737 x4738
compress
isid year y1
save "$derived/scf_households.dta", replace
