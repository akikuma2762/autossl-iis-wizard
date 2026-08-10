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
Export-ModuleMember -Function Build-WacsArguments