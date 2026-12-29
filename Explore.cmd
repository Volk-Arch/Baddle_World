@echo off
setlocal
cd /d "%~dp0" || exit /b 1
set "PLACE=street"
if not "%~1"=="" set "PLACE=%~1"

set "GODOT="
if defined BADDLE_GODOT if exist "%BADDLE_GODOT%" set "GODOT=%BADDLE_GODOT%"
if not defined GODOT if exist ".engine\Godot_v4.5.1-stable_win64.exe" set "GODOT=.engine\Godot_v4.5.1-stable_win64.exe"
if not defined GODOT (
  for %%E in (godot4.exe godot.exe) do (
    if not defined GODOT for /f "delims=" %%P in ('where %%E 2^>nul') do if not defined GODOT set "GODOT=%%P"
  )
)

if not defined GODOT (
  echo Godot 4.5.1 not found.
  echo Run PowerShell: powershell -ExecutionPolicy Bypass -File setup.ps1
  echo Or install Godot 4.5.1 and set BADDLE_GODOT to Godot_v4.5.1-stable_win64.exe.
  pause
  exit /b 1
)

"%GODOT%" --path . -- "%PLACE%"
if errorlevel 1 pause
endlocal
