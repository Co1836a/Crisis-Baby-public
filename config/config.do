* Every parameter of the project, in one place.
* Stata reads this file directly. Python reads the same file through code/lib/config.py.
* The "thesis" settings reproduce the May 2026 thesis, errors included (docs/thesis_audit_2026-11-19.md).

global waves            "1989 1992 1995 1998 2001 2004 2007 2010 2013 2016 2019"
global extract_vintage  "extract_2022usd"
global educ_coding      "thesis"
global deflation        "thesis"
global return_timing    "thesis"

global age_min      25
global age_max      75

global lambda_min   0
global lambda_step  0.1
global lambda_n     51

global base_seed    20261121
global holdout_open 0

* Allowed values
*   extract_vintage   extract_2022usd (thesis) | extract_2025usd
*   educ_coding       thesis (educ==12/13/14)  | corrected (edcl)
*   deflation         thesis (extract dollars deflated a second time) | single
*   return_timing     thesis (histories end in January of the year before the survey) | calendar
