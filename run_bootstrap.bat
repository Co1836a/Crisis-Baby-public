@echo off
rem Step 1.4: the bootstrap that redoes the lambda search in every draw (code\02_analysis\18_bootstrap.py).
rem It runs for several hours. It can be stopped at any time (close this window or press Ctrl+C) and started
rem again: finished chunks of draws are kept in data\derived\bootstrap\ and skipped, so a restart loses at
rem most the chunks that were in progress. Settings: boot_draws, boot_chunk and boot_jobs in config\config.do
rem (boot_jobs = number of processes; at most the number of processor cores, less one to keep Windows usable).
rem Do not change config\config.do or rebuild the data while it runs.
cd /d "%~dp0"
set PY=python
%PY% -c "import numpy, pandas, scipy" 2>nul
if errorlevel 1 set PY=py -3
%PY% -c "import numpy, pandas, scipy" 2>nul
if errorlevel 1 goto nopython
%PY% code\02_analysis\18_bootstrap.py run
if errorlevel 1 goto failed
%PY% code\02_analysis\18_bootstrap.py collect
echo.
echo Bootstrap finished: output\tables\bootstrap_draws.csv
pause
exit /b 0
:failed
echo.
echo The bootstrap stopped (see the message above). Finished chunks are kept: double-click again to go on.
pause
exit /b 1
:nopython
echo.
echo Python with numpy, pandas and scipy was not found. In a terminal in this folder run:
echo     python -m pip install -r requirements.txt
echo and then double-click this file again.
pause
exit /b 1
