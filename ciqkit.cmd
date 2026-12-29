@echo off
rem ciqkit.cmd - entry point for the toolkit on Windows (cmd, PowerShell, Git Bash).
rem -ExecutionPolicy Bypass applies to this one process only, so no system-wide
rem policy change is needed to run the unsigned .ps1 scripts.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0ciqkit.ps1" %*
exit /b %ERRORLEVEL%
