@echo off
setlocal
title Rastro MX
cd /d "%~dp0"
where.exe node.exe >nul 2>&1
if errorlevel 1 (
  echo Instale o Node.js LTS em https://nodejs.org/ e tente de novo.
  pause
  exit /b 1
)
node.exe tools\serve.mjs --open
if errorlevel 1 pause
endlocal
