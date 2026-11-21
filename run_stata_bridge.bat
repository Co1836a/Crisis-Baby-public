@echo off
rem Build, tests and then the bridge table: rebuilds the data and re-estimates the thesis regressions
rem under every step listed in bridge_run (config\config.do). About 25 minutes for all seven steps.
rem No Stata window; this window closes when Stata has finished.
rem Results: output\logs\run_all.log, output\logs\run_bridge.log, output\tables\bridge_stata.csv
call "%~dp0run_stata.bat" bridge
