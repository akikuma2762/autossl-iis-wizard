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

$res = $null
try {
    $res = Invoke-Pester -Path $Path -Output Detailed -PassThru
} catch {
    Write-Host "Invoke-Pester 發生例外: $_"
    exit 1
}

# Invoke-Pester 在找不到任何測試檔時會回傳 $null,不會拋出可攔截的例外;
# 若沿用 [int]$res.FailedCount 會變成 0,造成「沒有測試=成功」的假訊號。
# 因此把「沒有結果」與「TotalCount=0」都明確視為失敗。
if (-not $res -or $res.TotalCount -eq 0) {
    Write-Host "找不到任何測試檔案(Path: $Path),視為失敗。"
    exit 1
}

exit ([int]$res.FailedCount)
