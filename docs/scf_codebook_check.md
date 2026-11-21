# SCF codebook check (Step 0.7, 21 November 2026)

Which variables exist, in which waves, and whether they mean the same thing throughout.

Sources. 1989-2019: variable labels of the full public files in `data/raw/scf/full/` and of the summary
extracts (labels only, read from the file headers). 2022 and 2025:
the Fed's codebooks only (`codebk2022.txt`, `codebk2025.txt`: question text and codes, no statistics), the
2022 change list (`2022_scf_changes.txt`), the 2025 new-question document (`2025_scf_changes.pdf`) and the
current SAS program that defines the extract variables (`bulletin.macro.txt`). No 2022 or 2025 data were read.
The codebooks are about 2.8 million characters each and were read in the sections below, not end to end.

## Summary

| Item | Variable(s) | Waves | Same meaning throughout? | Use |
| --- | --- | --- | --- | --- |
| Replicate weights | X42001 file per wave | all | 999 replicates per the Fed's SE documentation (plan Step 0.7); to check when downloaded | Step 1.4; files still to download |
| In a plan on the current job | X4135 (respondent), X4735 (spouse) | 1989-2025 | yes: the same label in every file 1989-2019, and in 2022 and 2025 the question asks, aside from IRA or Keogh plans, whether the person is included in any pension, retirement or tax-deferred savings plan on this job (paraphrased) | eligibility = in a plan or eligible |
| Employer offers a plan | X4136, X4736 | 1989-2025 | yes; asked only if not in a plan (X4135 not 1) | |
| Eligible for the employer's plan | X4137, X4737; will be eligible X4138, X4738 | 1989-2025 | yes, same skip pattern | Step 1.5 control; Step 5.1 default exposure |
| Eligible for another plan, not participating | X11260, X11560 | 2004-2025 (2022: not in the added or removed lists; text read in 2025) | yes | finer eligibility from 2004 only |
| Plan type, per plan | X11001 and the other slots | 2004-2025 (before 2004: X4203, X4303, ... with other codes) | no: the slot layout changes in 2004 and the codes in 2010; public files merge 401(k), 403(b), thrift and 457 into code 2 | DB versus account plans; use the Fed's DBPLANCJ/DCPLANCJ, which handle the breaks |
| Years in the plan | X11002 | 2004-2025 | yes; top-coded at 50 | participants only |
| Years with the current employer | X4115 (respondent), X4715 (spouse); alternative answers X7679 (since year, from 1992) and X7199 (since age, from 1995) | 1989-2025 | yes: "How many years in total have you worked for this employer?"; -1 = under one year; top-coded at 50 | hired after 2006 = survey year - X4115 > 2006, or X7679 >= 2007 |
| Automatic enrolment | none | none | | no question in any wave (labels 1989-2019; plan module of the 2022 and 2025 codebooks). Plan B as in the plan: eligibility x hired after 2006 |
| Internet as an information source for saving and investing | X7112-X7121, X6865-X6868 (X6869 also in 2022 and 2025); code 5 "Internet/online service" | 1998-2025 in the extract (IINTERNET); the question exists from 1995 but the Fed sets IINTERNET to 0 in 1995 | yes from 1998 (code 5 in the macro and in both codebooks) | technology exposure (Step 5.1); the thesis measure |
| Internet as an information source for borrowing | X7101-X7110, X6849, X6861-X6864; code 5 | 1998-2025 (BINTERNET) | yes from 1998 | |
| Broader internet measure: deals with an institution online | X6600-X6613..., "how do you do business with this institution", internet code 12 | 1995-2013 | dropped after 2013 | |
| Broader internet measure: online banking | X7593 "used online banking in the past 12 months" (includes mobile devices) | 2016-2025 | yes from 2016 | |
| Uses a computer to manage money | X6497 | 2001-2013 | dropped; a new X6498 appears in 2025 (content not read) | |
| Extract INTERNET | built from the two above, plus IINTERNET or BINTERNET | 1995-2025 | **no**: through 2013 it is "deals with an institution online"; from 2016 "online banking". A break at 2016 | do not use as a single series without a 2016 break term |

## Whitelist variables for 2022 and 2025 (Step 0.8)

| Variable | Definition (extract) | Consistent with 1989-2019? |
| --- | --- | --- |
| AGE | X14, all years | yes |
| EDUC, EDCL | EDUC = X5931 from 2016 (built from X5901 before); EDCL from EDUC | yes from 2016; EDCL counts EDUC 12-15 as a degree from 2016 (12-14 before). The thesis coding (`educ == 12/13/14`) means something different again; see the audit |
| RACE | X6809 | **no, twice.** From 2022 the spouse's race is asked too (X8049-X8054), and the macro replaces the respondent's race with the spouse's answers when X8000 = 1, so RACE need not be the respondent's own answer (the meaning of X8000 is to check in the codebook). From 2025 the new Middle-Eastern code 7 is counted as white non-Hispanic, and the separate Hispanic questions (X7004, X7404) are removed. `race_white` therefore shifts slightly in 2025 |
| MARRIED | X8023 in (1, 2), all years | yes |
| KIDS | household listing, all years | yes |
| WGT, Y1, YY1 | | yes |

## What this changes in the plan

- **Step 1.5.** Plan eligibility exists in every wave (X4135/X4137/X4138, respondent and spouse). Eligibility
  for an account-type plan specifically cannot be told apart from eligibility for a DB plan among
  non-participants: X4136-X4138 ask about "any such plans".
- **Step 5.1, defaults.** No automatic-enrolment question exists in any wave. The default exposure is
  eligibility x hired after 2006 (from X4115), as the plan's Plan B. Tenure is top-coded at 50 years, which
  does not matter for this cut.
- **Step 5.1, technology.** IINTERNET (code 5 in the saving and investment sources) is the only internet
  measure defined the same way from 1998 to 2025. Online activity (institution use to 2013, online banking
  from 2016) is the broader measure, but it changes definition at 2016, so it needs a break term or must be
  used within one regime.
- **Race (2025).** The thesis's `race_white` uses the extract's RACE. In 2025 it includes the new
  Middle-Eastern category. Record it in the data section; a robustness check can recode code 7 out of the white
  category if needed, once the holdout is open.
- **Holdout.** Tenure (X4115), pension and eligibility items (X4135-X4138, X11xxx) and the internet items
  are not on the whitelist for 2022 and 2025. They stay sealed with the rest until Phase 4.

## Codebook locations used (for re-checking)

Character offsets within the Fed's codebook files, 2025 (2022 is similar): introduction and change lists
0-100,000; information sources and online banking 200,000-300,000; current job, tenure and pension
questions 1,000,000-1,200,000.
