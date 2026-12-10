@echo off
cd /d "%~dp0"
title ARENA ZERO - atualizador
powershell -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0atualizar.ps1"
if errorlevel 1 (
  echo.
  echo O atualizador encontrou um problema.
  pause
)
