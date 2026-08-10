param([string]$Path = "$PSScriptRoot")
$results = Join-Path $PSScriptRoot '_elevated-results.txt'
$ps = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
$isAdmin = ([Security.Principal.WindowsPrincipal] `
    [Security.Principal.WindowsIdentity]::GetCurrent()
).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

if (-not $isAdmin) {
    # Start-Process -Verb RunAs 產生的提權子行程,其起始工作目錄固定是
    # C:\Windows\System32,不是呼叫者當下的目錄。若 -Path 是相對路徑,
    # 提權後會在錯誤位置(C:\Windows\system32\...)找測試檔而找不到,
    # 因此提權前必須先把 $Path 轉成絕對路徑再傳給子行程。
    $absPath = $Path
    if (-not [System.IO.Path]::IsPathRooted($absPath)) {
        if (Test-Path -LiteralPath $absPath) {
            # 相對於目前(尚未提權)行程的工作目錄可以找到,正規化為絕對路徑
            $absPath = (Resolve-Path -LiteralPath $absPath).Path
        } else {
            # 找不到時不要依賴呼叫者當下的工作目錄(可能不可靠),改以本
            # 腳本所在目錄的上一層(repo root)為基準推導絕對路徑
            $repoRoot = Split-Path -Parent $PSScriptRoot
            $absPath = [System.IO.Path]::GetFullPath((Join-Path $repoRoot $absPath))
        }
    }

    if (Test-Path $results) { Remove-Item $results -Force }
    $p = Start-Process -FilePath $ps -Verb RunAs -Wait -PassThru -WorkingDirectory $PSScriptRoot -ArgumentList @(
        '-NoProfile','-ExecutionPolicy','Bypass','-File',"`"$PSCommandPath`"",'-Path',"`"$absPath`"")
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
} catch {
    Write-Host "提權分支發生例外: $_"
    $code = 1
} finally { Stop-Transcript | Out-Null }
exit $code
