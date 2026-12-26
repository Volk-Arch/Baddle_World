@echo off
setlocal
cd /d "%~dp0..\Baddle" || exit /b 1
set "BADDLE_WORLD=%~dp0."
set "BADDLE_DATA_PATH=%CD%\data\room-lab\baddle.baddle"
set "BADDLE_AUTO_LOAD=1"
echo Baddle World - http://127.0.0.1:5081/
echo Separate memory: %BADDLE_DATA_PATH%
".venv\Scripts\python.exe" run.py --world --port 5081
if errorlevel 1 pause
endlocal
