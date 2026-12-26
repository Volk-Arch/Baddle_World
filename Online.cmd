@echo off
setlocal
cd /d "%~dp0..\Baddle" || exit /b 1
set "BADDLE_WORLD=%~dp0."
set "BADDLE_DATA_PATH=%CD%\data\room-online\baddle.baddle"
set "BADDLE_AUTO_LOAD=1"
echo Baddle World - http://127.0.0.1:5082/
echo Public Web access. Separate memory: %BADDLE_DATA_PATH%
set "SITE=terminal"
if exist "%BADDLE_DATA_PATH%" set "SITE=continue"
".venv\Scripts\python.exe" run.py --world %SITE% --online --port 5082
if errorlevel 1 pause
endlocal
