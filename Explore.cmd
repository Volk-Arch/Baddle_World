@echo off
setlocal
cd /d "%~dp0" || exit /b 1
set "PLACE=street"
if not "%~1"=="" set "PLACE=%~1"
".engine\Godot_v4.5.1-stable_win64.exe" --path . -- "%PLACE%"
if errorlevel 1 pause
endlocal
