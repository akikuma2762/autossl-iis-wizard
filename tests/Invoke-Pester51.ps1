param([string]$Path = "$PSScriptRoot")
# WebAdministration 只在 Windows PowerShell 5.1 可用;若在 PS7 執行則轉呼 5.1
if ($PSVersionTable.PSVersion.Major -ge 6) {
    $ps = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
    & $ps -NoProfile -ExecutionPolicy Bypass -File $PSCommandPath -Path $Path
    exit $LASTEXITCODE
}
if (-not (Get-Module -ListAvailable -Name Pester | Where-Object { $_.Version -ge [version]'5.0.0' -and $_.Version -lt [version]'6.0.0' })) {
    Install-Module Pester -MinimumVersion 5.0.0 -MaximumVersion 5.99.99 -Force -Scope CurrentUser -SkipPublisherCheck -AllowClobber
}
Import-Module Pester -MinimumVersion 5.0.0 -MaximumVersion 5.99.99 -Force
$res = Invoke-Pester -Path $Path -Output Detailed -PassThru
exit ([int]$res.FailedCount)
