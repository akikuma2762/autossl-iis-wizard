function New-AutoSSLTestSite {
    param([string]$Name='autossl-test',[int]$Port=8980,[string]$HostHeader='autossl.test')
    Import-Module WebAdministration -ErrorAction Stop
    $root = Join-Path $env:TEMP "autossl-test-root"
    New-Item -ItemType Directory -Path $root -Force | Out-Null
    if (-not (Get-Website -Name $Name -ErrorAction SilentlyContinue)) {
        New-Website -Name $Name -PhysicalPath $root -Port $Port -HostHeader $HostHeader -Force | Out-Null
    }
    return (Get-Website -Name $Name)
}
function Remove-AutoSSLTestSite {
    param([string]$Name='autossl-test')
    Import-Module WebAdministration -ErrorAction SilentlyContinue
    if (Get-Website -Name $Name -ErrorAction SilentlyContinue) { Remove-Website -Name $Name }
    Get-ChildItem Cert:\LocalMachine\My |
        Where-Object FriendlyName -eq 'AutoSSL-Mock' | Remove-Item -Force -ErrorAction SilentlyContinue
}
