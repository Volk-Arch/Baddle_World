@echo off
setlocal
cd /d "%~dp0" || exit /b 1
set "PLACE=lesson"
if /i "%~1"=="show" set "PLACE=show"
if /i "%~1"=="objects" set "PLACE=objects"
if /i "%~1"=="reading" set "PLACE=reading"
if /i "%~1"=="walk" set "PLACE=walk"
if /i "%~1"=="outing" set "PLACE=outing"
if /i "%~1"=="outing_quiet" set "PLACE=outing_quiet"
if not defined BADDLE_ROOT set "BADDLE_ROOT=%~dp0..\Baddle"
if not exist "%BADDLE_ROOT%\.venv\Scripts\python.exe" goto nocode
"%BADDLE_ROOT%\.venv\Scripts\python.exe" -B -c "import os,sys; from pathlib import Path; sys.path.insert(0,os.environ['BADDLE_ROOT']); from world.mentor_voice import prepare; prepare(Path.cwd())"
if errorlevel 1 goto fail
goto play
:nocode
if not exist "media\mentor\source.txt" goto fail
:play
call Explore.cmd %PLACE%
exit /b %errorlevel%
:fail
echo Prepare Baddle and its local Russian Piper voice first.
pause
exit /b 1
