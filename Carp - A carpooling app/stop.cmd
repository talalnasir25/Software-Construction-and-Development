@echo off
rem Stops everything that start.cmd started.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\stop.ps1"
set code=%errorlevel%
pause
exit /b %code%
