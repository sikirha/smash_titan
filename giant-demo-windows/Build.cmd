@echo off
rem Builds GiantArena.pck from ..\giant-demo with the Godot 4.7.2 editor on this PC.
rem Set GODOT to the editor exe, or put its path in godot-path.txt next to this file.
setlocal
pushd "%~dp0"
if not defined GODOT if exist "godot-path.txt" set /p GODOT=<"godot-path.txt"
if not defined GODOT (
  echo Godot editor not found. Set GODOT or write its full path into godot-path.txt.
  popd & exit /b 1
)
if exist "GiantArena.pck" copy /y "GiantArena.pck" "GiantArena.pck.previous-pack" >nul
"%GODOT%" --headless --path "%~dp0..\giant-demo" --export-pack "Windows Desktop" "%~dp0GiantArena.pck"
if errorlevel 1 (
  echo Build failed.
  popd & exit /b 1
)
copy /y "%~dp0..\giant-demo\scripts\*.gd" "%~dp0scripts\" >nul
echo Built GiantArena.pck
popd
