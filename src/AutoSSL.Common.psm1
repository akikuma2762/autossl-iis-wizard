$script:AutoSSLLog = New-Object System.Text.StringBuilder

function Write-AutoSSLLog {
    param(
        [Parameter(Mandatory)][string]$Message,
        [ValidateSet('Info','Warn','Error')][string]$Level = 'Info'
    )
    $ts = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
    $line = "[$ts] [$($Level.ToUpper())] $Message"
    [void]$script:AutoSSLLog.AppendLine($line)
    return $line
}
function Get-AutoSSLLog { return $script:AutoSSLLog.ToString() }
function Clear-AutoSSLLog { $script:AutoSSLLog = New-Object System.Text.StringBuilder }
function Test-IsAdmin {
    return [bool]([Security.Principal.WindowsPrincipal] `
        [Security.Principal.WindowsIdentity]::GetCurrent()
    ).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}
Export-ModuleMember -Function Write-AutoSSLLog,Get-AutoSSLLog,Clear-AutoSSLLog,Test-IsAdmin
