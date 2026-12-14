@echo off
rem Usage: run_test.bat [test name without .gd]   (default: _cap31_cut)
cd /d c:\wave-game
set T=%~1
if "%T%"=="" set T=_cap31_cut
C:\tools\Godot_v4.7.2-stable_win64_console.exe --path . -s tests/%T%.gd
echo.
echo Exit code: %ERRORLEVEL%
pause
