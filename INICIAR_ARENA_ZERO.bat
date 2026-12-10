@echo off
cd /d "%~dp0"
title ARENA ZERO - servidor local
powershell -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0server.ps1"
if errorlevel 1 (
  echo.
  echo Nao foi possivel iniciar o servidor local.
  pause
)
