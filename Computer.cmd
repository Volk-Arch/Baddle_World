@echo off
setlocal
cd /d "%~dp0..\Baddle" || exit /b 1
set "BADDLE_WORLD=%~dp0."
echo Public Web terminal. Mouse or keyboard. ESC exits. No Baddle memory.
".venv\Scripts\python.exe" scripts\world_terminal.py --online
if errorlevel 1 pause
endlocal
