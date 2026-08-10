param([string]$Destination = (Join-Path $PSScriptRoot '..\engine'))
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$rel = Invoke-RestMethod 'https://api.github.com/repos/win-acme/win-acme/releases/latest' -Headers @{ 'User-Agent'='AutoSSL' }
$asset = $rel.assets | Where-Object { $_.name -match 'x64.*trimmed.*\.zip$' -or $_.name -match 'x64.*pluggable.*\.zip$' } | Select-Object -First 1
if (-not $asset) { $asset = $rel.assets | Where-Object name -match 'x64.*\.zip$' | Select-Object -First 1 }
if (-not $asset) { throw '找不到 win-acme x64 zip 資產。' }
$zip = Join-Path $env:TEMP $asset.name
Invoke-WebRequest $asset.browser_download_url -OutFile $zip -UseBasicParsing
New-Item -ItemType Directory -Path $Destination -Force | Out-Null
Expand-Archive -Path $zip -DestinationPath $Destination -Force
$wacs = Join-Path $Destination 'wacs.exe'
if (-not (Test-Path $wacs)) { throw "解壓後找不到 wacs.exe 於 $Destination" }
Write-Host "win-acme 已就緒: $wacs (版本 $($rel.tag_name))"
return $wacs