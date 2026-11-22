@echo off
rem Step 1.4 tables only (code\02_analysis\17_replicate_se.do and 18_bootstrap.do), on the data of the last
rem build: no rebuild and no tests, so it takes minutes. Needs the replicate estimates and the draw-1 check
rem from Python first. Log: output\logs\run_only.log
call "%~dp0run_stata.bat" only 17_replicate_se 18_bootstrap
