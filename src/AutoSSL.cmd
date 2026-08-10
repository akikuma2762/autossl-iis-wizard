@echo off
setlocal
set "PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
set "WIZ=%~dp0AutoSSL.Wizard.ps1"
set "EXTRA="
if /I "%~1"=="/validate" set "EXTRA=-ValidateXaml"

net session >nul 2>&1
if %errorlevel% NEQ 0 (
  "%PS%" -NoProfile -ExecutionPolicy Bypass -Command "Start-Process -FilePath '%PS%' -Verb RunAs -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-STA','-File','%WIZ%','%EXTRA%'"
  goto :eof
)
"%PS%" -NoProfile -ExecutionPolicy Bypass -STA -File "%WIZ%" %EXTRA%
