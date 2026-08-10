@echo off
setlocal
set "PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
set "WIZ=%~dp0AutoSSL.Wizard.ps1"
set "EXTRA="
if /I "%~1"=="/validate" set "EXTRA=-ValidateXaml"

net session >nul 2>&1
if %errorlevel% NEQ 0 (
  if "%~1"=="" (
    "%PS%" -NoProfile -ExecutionPolicy Bypass -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
  ) else (
    "%PS%" -NoProfile -ExecutionPolicy Bypass -Command "Start-Process -FilePath '%~f0' -ArgumentList '%*' -Verb RunAs"
  )
  goto :eof
)
"%PS%" -NoProfile -ExecutionPolicy Bypass -STA -File "%WIZ%" %EXTRA%
