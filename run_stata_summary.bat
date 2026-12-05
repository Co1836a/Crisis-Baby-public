@echo off
rem Summary statistics only (code\02_analysis\21_summary.do: thesis Table 1 on the corrected data and the series
rem behind Figures 1, 2 and 7), on the data of the last build: no rebuild, no tests, no regression. Under a minute.
rem Log: output\logs\run_only.log
call "%~dp0run_stata.bat" only 21_summary
