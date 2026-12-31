@echo off
rem Moves a demo driver along the route, to show the live map with one phone. See README.md.
rem   scripts\demo-drive.cmd                    Kashif Gill, 90 seconds
rem   scripts\demo-drive.cmd naveed.lodhi 60    another demo driver, 60 seconds
pushd "%~dp0..\backend"
node src/demo/drive.ts %*
set code=%errorlevel%
popd
pause
exit /b %code%
