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
Export-ModuleMember -Function Get-AutoSSLSites,Get-SiteCertInfo
