@echo off
rem Runs the Stata part of the project in the background, with no Stata window.
rem Double-click this file, or run it from a terminal. Results: output\logs\run_all.log
rem With the word bridge after it (or run_stata_bridge.bat): the bridge table as well, output\logs\run_bridge.log
rem Everything after the file name is passed to run_all.do (tables, or only followed by script names; see run_all.do).
rem Edit the path below if Stata is installed somewhere else.
set STATA="C:\Program Files\StataNow19\StataSE-64.exe"
cd /d "%~dp0"
%STATA% /e do run_all.do %*
