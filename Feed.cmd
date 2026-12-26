@echo off
setlocal
cd /d "%~dp0..\Baddle" || exit /b 1
set "BADDLE_WORLD=%~dp0."
set "BADDLE_DATA_PATH=%CD%\data\room-feed\baddle.baddle"
set "BADDLE_AUTO_LOAD=1"
echo Baddle World - http://127.0.0.1:5084/
echo Automatic public Wikipedia and NASA feeds. First touch switches to manual browsing.
echo Separate memory: %BADDLE_DATA_PATH%
set "SITE=terminal"
if exist "%BADDLE_DATA_PATH%" set "SITE=continue"
".venv\Scripts\python.exe" run.py --world %SITE% --online --feed --port 5084
if errorlevel 1 pause
endlocal
