@echo off
rem Build, tests and then the Phase 1 tables (code\02_analysis\1x_*.do).
rem No Stata window; this window closes when Stata has finished.
rem Results: output\logs\run_all.log, output\logs\run_tables.log, output\tables\*.csv
call "%~dp0run_stata.bat" tables
