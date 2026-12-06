@echo off
rem The whole pipeline in one go (run_pipeline.py): build, tests, lambda searches, replicate loops, bootstrap,
rem Stata tables, comparison with Python, bridge table, and the paper's numbers, tables and figures.
rem Several hours on a first run; a second run on an unchanged specification skips the finished loops.
rem Everything after the file name is passed on, e.g.  run_pipeline.bat --from tables   or   --list
rem Do not change config\config.do while it runs. Log of the commands: output\logs\pipeline.log
cd /d "%~dp0"
set PY=python
%PY% -c "import numpy, pandas, scipy" 2>nul
if errorlevel 1 set PY=py -3
%PY% run_pipeline.py %*
echo.
pause
