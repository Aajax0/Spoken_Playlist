@echo off
rem Runs dev-install.ps1 even when PowerShell's execution policy blocks script files.
rem The bypass applies to this one run only; no system setting is changed.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0dev-install.ps1" %*
