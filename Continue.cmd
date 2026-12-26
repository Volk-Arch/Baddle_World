@echo off
setlocal
cd /d "%~dp0..\Baddle" || exit /b 1
set "BADDLE_WORLD=%~dp0."
set "ORIGIN=%CD%\data\life-20261225\final.baddle"
set "BADDLE_DATA_PATH=%CD%\data\life-20261225\continuation.baddle"
set "BADDLE_AUTO_LOAD=1"
if not exist "%BADDLE_DATA_PATH%" (
  if not exist "%ORIGIN%" (
    echo No final checkpoint at %ORIGIN%
    pause
    exit /b 1
  )
  copy /b /-y "%ORIGIN%" "%BADDLE_DATA_PATH%" >nul
  if errorlevel 1 exit /b 1
)
echo Baddle World - http://127.0.0.1:5083/
echo Continuing a copy in the updated city with public Web access.
echo %BADDLE_DATA_PATH%
".venv\Scripts\python.exe" run.py --world --online --port 5083
if errorlevel 1 pause
endlocal
