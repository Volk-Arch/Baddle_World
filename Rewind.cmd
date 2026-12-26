@echo off
setlocal DisableDelayedExpansion
cd /d "%~dp0..\Baddle" || exit /b 1
set "VIDEO=%~f1"
if not defined VIDEO set "VIDEO=%~dp0example\Bench-camera.mp4"
echo REWIND - local video analysis. Drop a video on this launcher or run the example.
".venv\Scripts\python.exe" scripts\rewind_video.py "%VIDEO%"
pause
endlocal
