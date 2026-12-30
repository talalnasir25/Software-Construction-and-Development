@echo off
rem Builds the app and saves it as D:\SCD-Mobile-App\APK\Carp.apk
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0build-apk.ps1"
set code=%errorlevel%
pause
exit /b %code%
