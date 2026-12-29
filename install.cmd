@echo off
rem install.cmd - put the `ciqkit` command on your PATH. See install.ps1.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0install.ps1" %*
exit /b %ERRORLEVEL%
