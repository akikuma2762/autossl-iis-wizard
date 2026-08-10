param([switch]$Mock,[switch]$ValidateXaml)
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
Import-Module (Join-Path $root 'AutoSSL.Common.psm1') -Force
Import-Module (Join-Path $root 'AutoSSL.Iis.psm1') -Force
Import-Module (Join-Path $root 'AutoSSL.Engine.psm1') -Force
Add-Type -AssemblyName PresentationFramework

[xml]$xaml = Get-Content (Join-Path $root 'AutoSSL.Window.xaml') -Raw
$reader = New-Object System.Xml.XmlNodeReader $xaml
$win = [Windows.Markup.XamlReader]::Load($reader)
$named = 'SitesGrid','Step1','Step2','Step3','HostsBox','EmailBox','TosCheck','ValidationMsg','LogBox','BackBtn','NextBtn'
$ui = @{}
foreach ($n in $named) {
    $ui[$n] = $win.FindName($n)
    if (-not $ui[$n]) { throw "XAML 缺少具名元件:$n" }
}
if ($ValidateXaml) { Write-Host 'XAML 驗證通過'; exit 0 }

if (-not (Test-IsAdmin)) {
    [Windows.MessageBox]::Show('請以系統管理員身分執行此精靈(需要操作 IIS 站台與憑證)。','AutoSSL for IIS','OK','Warning') | Out-Null
    exit 1
}

$script:step = 1
$script:selectedSite = $null

function Show-Step($n) {
    $ui.Step1.Visibility = if ($n -eq 1) {'Visible'} else {'Collapsed'}
    $ui.Step2.Visibility = if ($n -eq 2) {'Visible'} else {'Collapsed'}
    $ui.Step3.Visibility = if ($n -eq 3) {'Visible'} else {'Collapsed'}
    $ui.BackBtn.IsEnabled = ($n -gt 1)
    $ui.NextBtn.Content = if ($n -eq 2) {'開始簽發'} elseif ($n -eq 3) {'完成'} else {'下一步'}
    $script:step = $n
}

# 載入站台
$rows = Get-AutoSSLSites | ForEach-Object {
    [pscustomobject]@{ Id=$_.Id; Name=$_.Name; BindingsText=($_.Bindings -join '; ');
        HttpsHosts=$_.HttpsHosts; CertStatus=$_.CertStatus; CertNotAfter=$_.CertNotAfter }
}
$ui.SitesGrid.ItemsSource = $rows

$ui.BackBtn.Add_Click({ if ($script:step -gt 1) { Show-Step ($script:step - 1) } })
$ui.NextBtn.Add_Click({
    switch ($script:step) {
        1 {
            $sel = $ui.SitesGrid.SelectedItem
            if (-not $sel) { [Windows.MessageBox]::Show('請先選擇一個站台。'); return }
            $script:selectedSite = $sel
            if ($sel.HttpsHosts) { $ui.HostsBox.Text = ($sel.HttpsHosts -join ',') }
            Show-Step 2
        }
        2 {
            $ui.ValidationMsg.Text = ''
            $hosts = ($ui.HostsBox.Text -split ',') | ForEach-Object { $_.Trim() } | Where-Object { $_ }
            $email = $ui.EmailBox.Text.Trim()
            if (-not $hosts) { $ui.ValidationMsg.Text = '請輸入至少一個網域。'; return }
            if ($email -notmatch '^[^@\s]+@[^@\s]+\.[^@\s]+$') { $ui.ValidationMsg.Text = 'Email 格式不正確。'; return }
            if (-not $ui.TosCheck.IsChecked) { $ui.ValidationMsg.Text = '需同意服務條款。'; return }
            Show-Step 3
            Clear-AutoSSLLog
            $ui.LogBox.Text = '開始執行…'
            try {
                $r = Invoke-AutoSSLIssuance -SiteId $script:selectedSite.Id -SiteName $script:selectedSite.Name `
                        -Hosts $hosts -Email $email -AcceptTos -Mock:$Mock
                $ui.LogBox.Text = $r.Log + "`r`n" + ($(if ($r.Success) {
                    "✅ 完成。憑證指紋 $($r.Thumbprint),到期 $($r.NotAfter)。已建立每日續期排程 AutoSSL-Renew。"
                } else { "❌ 失敗,請檢視上方記錄。" }))
            } catch {
                $ui.LogBox.Text = (Get-AutoSSLLog) + "`r`n❌ 例外:$($_.Exception.Message)"
            }
        }
        3 { $win.Close() }
    }
})

Show-Step 1
[void]$win.ShowDialog()
