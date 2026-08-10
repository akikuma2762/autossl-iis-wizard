$ErrorActionPreference = 'Stop'
$iscc = (Get-Command ISCC.exe -ErrorAction SilentlyContinue).Source
if (-not $iscc) {
    foreach ($p in @("${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe","$env:ProgramFiles\Inno Setup 6\ISCC.exe")) {
        if (Test-Path $p) { $iscc = $p; break }
    }
}
if (-not $iscc) {
    $url = 'https://jrsoftware.org/download.php/is.exe'
    $exe = Join-Path $env:TEMP 'innosetup.exe'
    Invoke-WebRequest $url -OutFile $exe -UseBasicParsing
    Start-Process $exe -ArgumentList '/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART' -Wait
    $iscc = "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe"
}
if (-not (Test-Path (Join-Path $PSScriptRoot '..\engine\wacs.exe'))) {
    throw '缺少 engine\wacs.exe,請先執行 tools\Get-WinAcme.ps1。'
}
& $iscc (Join-Path $PSScriptRoot 'AutoSSL.iss')
if ($LASTEXITCODE -ne 0) { throw 'Inno Setup 編譯失敗。' }
$out = Join-Path $PSScriptRoot 'Output\AutoSSL-Setup.exe'
if (-not (Test-Path $out)) { throw "找不到輸出 $out" }
Write-Host "安裝包已產生:$out"
