@echo off
setlocal
pushd "%~dp0"
if not exist "GiantArena.pck" call "%~dp0Build.cmd"
if not exist "GiantArena.pck" (
  echo GiantArena.pck is missing. Run Build.cmd first.
  pause
  exit /b 1
)
start "" "%~dp0GiantArena.exe" --main-pack "%~dp0GiantArena.pck" --rendering-method gl_compatibility --windowed --screen 0 --single-window --resolution 1024x640 --position 60,60 --log-file "%~dp0play.log"
popd
