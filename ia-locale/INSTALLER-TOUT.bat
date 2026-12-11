@echo off
REM Installe toute la configuration IA locale (Ollama, modele debride, AnythingLLM, Kiwix, Wikipedia FR).
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0installer-ia-locale.ps1"
