function Build-WacsArguments {
    param(
        [Parameter(Mandatory)][int]$SiteId,
        [Parameter(Mandatory)][string[]]$Hosts,
        [Parameter(Mandatory)][string]$Email,
        [switch]$AcceptTos
    )
    $clean = @($Hosts | Where-Object { $_ -and $_.Trim() } | ForEach-Object { $_.Trim() })
    if ($clean.Count -eq 0) { throw '至少需要一個網域(Hosts)。' }
    $wacs = @(
        '--target','iis',
        '--siteid',"$SiteId",
        '--host',($clean -join ','),
        '--emailaddress',$Email,
        '--installation','iis',
        '--store','certificatestore'
    )
    if ($AcceptTos) { $wacs += '--accepttos' }
    return $wacs
}

function Register-AutoSSLRenewTask {
    param([string]$EnginePath,[switch]$Mock)
    $name = 'AutoSSL-Renew'
    if ($Mock) {
        $action = New-ScheduledTaskAction -Execute 'cmd.exe' -Argument '/c echo AutoSSL mock renew'
    } else {
        $action = New-ScheduledTaskAction -Execute $EnginePath -Argument '--renew --verbose'
    }
    $trigger  = New-ScheduledTaskTrigger -Daily -At 3am
    $settings = New-ScheduledTaskSettingsSet -StartWhenAvailable
    $principal= New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest
    Register-ScheduledTask -TaskName $name -Action $action -Trigger $trigger `
        -Settings $settings -Principal $principal -Force | Out-Null
    return $name
}

function Invoke-AutoSSLIssuance {
    param(
        [Parameter(Mandatory)][int]$SiteId,
        [Parameter(Mandatory)][string]$SiteName,
        [Parameter(Mandatory)][string[]]$Hosts,
        [Parameter(Mandatory)][string]$Email,
        [switch]$AcceptTos,
        [switch]$Mock,
        [string]$EnginePath = (Join-Path $PSScriptRoot '..\engine\wacs.exe')
    )
    $clean = @($Hosts | Where-Object { $_ -and $_.Trim() } | ForEach-Object { $_.Trim() })
    if ($Mock) {
        Write-AutoSSLLog -Message "模擬簽發:$($clean -join ',')" -Level Info | Out-Null
        $cert = New-SelfSignedCertificate -DnsName $clean `
            -CertStoreLocation Cert:\LocalMachine\My -FriendlyName 'AutoSSL-Mock'
        foreach ($h in $clean) { Set-SiteHttpsBinding -SiteName $SiteName -HostHeader $h -Thumbprint $cert.Thumbprint | Out-Null }
        Register-AutoSSLRenewTask -Mock | Out-Null
        return [pscustomobject]@{ Success=$true; Thumbprint=$cert.Thumbprint; NotAfter=$cert.NotAfter; Mock=$true; Log=(Get-AutoSSLLog) }
    }
    if (-not (Test-Path $EnginePath)) { throw "找不到 win-acme 引擎:$EnginePath" }
    $wacsArgs = Build-WacsArguments -SiteId $SiteId -Hosts $clean -Email $Email -AcceptTos:$AcceptTos
    Write-AutoSSLLog -Message "執行 win-acme: $($wacsArgs -join ' ')" -Level Info | Out-Null
    $output = & $EnginePath @wacsArgs 2>&1
    $output | ForEach-Object { Write-AutoSSLLog -Message "$_" -Level Info | Out-Null }
    $ok = ($LASTEXITCODE -eq 0)
    $ci = if ($ok) { Get-SiteCertInfo -SiteName $SiteName } else { $null }
    if ($ok) { Register-AutoSSLRenewTask -EnginePath $EnginePath | Out-Null }
    return [pscustomobject]@{
        Success=$ok; Thumbprint=($ci.Thumbprint); NotAfter=($ci.NotAfter); Mock=$false; Log=(Get-AutoSSLLog)
    }
}
Export-ModuleMember -Function Build-WacsArguments,Invoke-AutoSSLIssuance,Register-AutoSSLRenewTask