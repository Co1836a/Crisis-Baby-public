@echo off
rem Phase 2 tables only (code\02_analysis\19_age_profiles.do and 20_strength.do), on the data of the last build:
rem no rebuild and no tests, so it takes minutes. Needs the lambda pairs, the replicate estimates and the grid
rem from Python first (19_age_profiles.py search and replicates; 20_strength.py replicates and grid).
rem Log: output\logs\run_only.log
call "%~dp0run_stata.bat" only 19_age_profiles 20_strength
