function Get-SiteCertInfo {
    param([Parameter(Mandatory)][string]$SiteName)
    Import-Module WebAdministration -ErrorAction Stop
    $https = Get-WebBinding -Name $SiteName -Protocol https -ErrorAction SilentlyContinue
    if (-not $https) { return $null }
    $thumb = ($https | Select-Object -First 1).certificateHash
    if (-not $thumb) { return $null }
    $cert = Get-Item "Cert:\LocalMachine\My\$thumb" -ErrorAction SilentlyContinue
    if (-not $cert) { return $null }
    $status = if ($cert.NotAfter -lt (Get-Date)) { 'Expired' }
              elseif ($cert.NotAfter -lt (Get-Date).AddDays(30)) { 'Expiring' }
              else { 'Valid' }
    [pscustomobject]@{ Thumbprint=$thumb; NotAfter=$cert.NotAfter; Status=$status }
}

function Get-AutoSSLSites {
    Import-Module WebAdministration -ErrorAction Stop
    Get-Website | ForEach-Object {
        $name = $_.Name
        $binds = @(Get-WebBinding -Name $name | ForEach-Object { "$($_.protocol) $($_.bindingInformation)" })
        $httpsHosts = @(Get-WebBinding -Name $name -Protocol https |
            ForEach-Object { ($_.bindingInformation -split ':')[-1] } | Where-Object { $_ })
        $ci = Get-SiteCertInfo -SiteName $name
        [pscustomobject]@{
            Id          = [int]$_.Id
            Name        = $name
            Bindings    = $binds
            HttpsHosts  = $httpsHosts
            CertNotAfter= if ($ci) { $ci.NotAfter } else { $null }
            CertStatus  = if ($ci) { $ci.Status } else { 'None' }
        }
    }
}
function Set-SiteHttpsBinding {
    param(
        [Parameter(Mandatory)][string]$SiteName,
        [Parameter(Mandatory)][string]$HostHeader,
        [Parameter(Mandatory)][string]$Thumbprint,
        [int]$Port = 443
    )
    Import-Module WebAdministration -ErrorAction Stop
    $existing = Get-WebBinding -Name $SiteName -Protocol https -Port $Port -HostHeader $HostHeader -ErrorAction SilentlyContinue
    if (-not $existing) {
        New-WebBinding -Name $SiteName -Protocol https -Port $Port -HostHeader $HostHeader -SslFlags 1 | Out-Null
    }
    # 以 netsh 綁定憑證到 SNI hostname:port(SslFlags=1 用 hostnameport)
    $appid = '{00000000-0000-0000-0000-000000000000}'
    $store = 'My'
    & netsh http delete sslcert hostnameport="$HostHeader`:$Port" 2>$null | Out-Null
    $out = & netsh http add sslcert hostnameport="$HostHeader`:$Port" certhash=$Thumbprint appid="$appid" certstorename=$store
    if ($LASTEXITCODE -ne 0) { throw "netsh 綁定憑證失敗: $out" }
    return $true
}

Export-ModuleMember -Function Get-AutoSSLSites,Get-SiteCertInfo,Set-SiteHttpsBinding
