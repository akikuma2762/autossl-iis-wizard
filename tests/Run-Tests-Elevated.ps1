param([string]$Path = "$PSScriptRoot")
$results = Join-Path $PSScriptRoot '_elevated-results.txt'
$ps = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
$isAdmin = ([Security.Principal.WindowsPrincipal] `
    [Security.Principal.WindowsIdentity]::GetCurrent()
).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

if (-not $isAdmin) {
    if (Test-Path $results) { Remove-Item $results -Force }
    $p = Start-Process -FilePath $ps -Verb RunAs -Wait -PassThru -ArgumentList @(
        '-NoProfile','-ExecutionPolicy','Bypass','-File',"`"$PSCommandPath`"",'-Path',"`"$Path`"")
    Write-Host "== 提權測試輸出 ($results) =="
    if (Test-Path $results) { Get-Content $results }
    exit $p.ExitCode
}

# 已提權分支
Start-Transcript -Path $results -Force | Out-Null
$code = 1
try {
    . "$PSScriptRoot\_TestPrereqs.ps1"
    Assert-TestPrereqs
    & "$PSScriptRoot\Invoke-Pester51.ps1" -Path $Path
    $code = $LASTEXITCODE
} finally { Stop-Transcript | Out-Null }
exit $code
