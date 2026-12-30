@echo off
rem Starts the database, the AI and the backend. See README.md.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\start.ps1" %*
set code=%errorlevel%
pause
exit /b %code%
