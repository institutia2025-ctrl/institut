@echo off
REM Lance le diagnostic IA locale (lecture seule, n installe rien).
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0diagnostic-ia-locale.ps1"
