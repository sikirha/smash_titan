@echo off
rem 회귀 테스트 전체 실행 (Windows). GODOT 환경변수에 Godot 4.7.2 실행 파일 경로를 넣는다.
setlocal enabledelayedexpansion
cd /d "%~dp0.."
if "%GODOT%"=="" set GODOT=godot
if not exist .godot\test-logs mkdir .godot\test-logs
"%GODOT%" --headless --path . --import >nul 2>&1
set FAILED=0
for %%T in (grip_input26 crawl26 pointer_grip24 heel_assist26 weapon_hits24 dino_play25 duel_rounds25 rex_throw21 arena_throw21 arena_rock22 growth27 prologue28 balance29 natural_fall30 scale31 thrash32 city33 mode_switch34 tether35 kick36 story37 tutorial38 village39 dojo40 jurassic41 touch46 iceage42 medieval43 egypt44 modern45 contact47 fightback48) do (
  "%GODOT%" --headless --path . -s res://tests/%%T.gd > .godot\test-logs\%%T.log 2>&1
  if errorlevel 1 (echo FAIL %%T & set FAILED=1) else (findstr /b "FAIL" .godot\test-logs\%%T.log >nul && (echo FAIL %%T & set FAILED=1) || echo ok   %%T)
)
exit /b !FAILED!
