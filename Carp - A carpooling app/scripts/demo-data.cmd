@echo off
rem Fills Carp with demo data. See scripts\demo-data.ps1 and README.md.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0demo-data.ps1" %*
set code=%errorlevel%
pause
exit /b %code%
