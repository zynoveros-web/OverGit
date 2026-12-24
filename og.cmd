@echo off
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0og.ps1" %*
exit /b %ERRORLEVEL%
