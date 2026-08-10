$ErrorActionPreference = 'Stop'
$isccPaths = @(
    "$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe",
    "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe",
    "$env:ProgramFiles\Inno Setup 6\ISCC.exe"
)
$iscc = (Get-Command ISCC.exe -ErrorAction SilentlyContinue).Source
if (-not $iscc) { $iscc = $isccPaths | Where-Object { Test-Path $_ } | Select-Object -First 1 }
if (-not $iscc) {
    winget install --id JRSoftware.InnoSetup -e --silent --accept-package-agreements --accept-source-agreements | Out-Null
    $iscc = $isccPaths | Where-Object { Test-Path $_ } | Select-Object -First 1
}
if (-not $iscc) { throw '找不到也無法安裝 Inno Setup(ISCC.exe)。請先手動安裝 Inno Setup 6。' }
if (-not (Test-Path (Join-Path $PSScriptRoot '..\engine\wacs.exe'))) {
    throw '缺少 engine\wacs.exe,請先執行 tools\Get-WinAcme.ps1。'
}
& $iscc (Join-Path $PSScriptRoot 'AutoSSL.iss')
if ($LASTEXITCODE -ne 0) { throw 'Inno Setup 編譯失敗。' }
$out = Join-Path $PSScriptRoot 'Output\AutoSSL-Setup.exe'
if (-not (Test-Path $out)) { throw "找不到輸出 $out" }
Write-Host "安裝包已產生:$out"
