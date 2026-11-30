@echo off
rem Forwards arguments, e.g. setup.bat -Yes. setup-source.ps1 asks for administrator rights itself.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0setup-source.ps1" %*
pause
