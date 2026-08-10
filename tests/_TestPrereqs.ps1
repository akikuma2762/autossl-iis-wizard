function Assert-TestPrereqs {
    $isAdmin = ([Security.Principal.WindowsPrincipal] `
        [Security.Principal.WindowsIdentity]::GetCurrent()
    ).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    if (-not $isAdmin) { throw '測試需以系統管理員身分執行(IIS/憑證/排程操作需提權)。' }

    $w3svc = Get-Service -Name W3SVC -ErrorAction SilentlyContinue
    if (-not $w3svc) { throw '找不到 IIS(W3SVC)。請先安裝 IIS 再測試。' }
    if ($w3svc.Status -ne 'Running') { Start-Service W3SVC }
}
