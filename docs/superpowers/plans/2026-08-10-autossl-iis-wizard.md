# AutoSSL for IIS — 憑證自動更新精靈 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 打造一個通用的 IIS HTTPS 憑證自動更新 turnkey 安裝包(`setup.exe`):最終使用者填「網域 / Email / 選 IIS 站台」即自動簽發 Let's Encrypt 憑證、繫結 IIS、建立每日自動續期。

**Architecture:** 三層 — 引擎層 win-acme(`wacs.exe`,內嵌)負責簽發/繫結/續期;精靈層 PowerShell + WPF 收集輸入並呼叫引擎;封裝層 Inno Setup 打包成單一 `setup.exe`。核心邏輯抽成可測模組(Pester),WPF 只做薄 UI。本機無對外網域,測試走自簽/模擬(`-Mock`)。

**Tech Stack:** Windows PowerShell 5.1、WPF (PresentationFramework)、win-acme、Pester v5、Inno Setup、IISAdministration/WebAdministration。

## Global Constraints

- **執行環境**：必須相容 **Windows PowerShell 5.1**(`%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe`),不得假設 PowerShell 7 存在。
- **WPF 啟動**：視窗一律以 `-STA` 執行;精靈需系統管理員權限(UAC 提權)。
- **安裝路徑**：`C:\Program Files\AutoSSL-IIS\`。
- **產品顯示名稱**：`AutoSSL for IIS — 憑證自動更新精靈`。
- **引擎**：win-acme(Apache-2.0,可散布);預設 **HTTP-01** 驗證;`--installation iis --store certificatestore`。
- **交付語言**：所有使用者可見文字與文件用**繁體中文**。
- **測試模式**:本機測試一律用 `-Mock`(自簽憑證),不對真實 Let's Encrypt 簽發。
- **檔案編碼(關鍵)**:所有含中文字串的 `.ps1`/`.psm1`/`.cmd` 檔**必須存成 UTF-8 with BOM**。Windows PowerShell 5.1 無 BOM 時會以系統 Big5 codepage 誤讀繁中,導致剖析錯誤(未結束字串/缺右大括號)。純 ASCII 檔可無 BOM。
- **Pester 版本**:一律鎖定 **v5**(`-MinimumVersion 5.0.0 -MaximumVersion 5.99.99`)。PSGallery 已有 v6,其 `-Output Detailed` 參數在 v6 會拋 `AmbiguousParameter`。首次安裝前若無 NuGet provider,先 `Install-PackageProvider -Name NuGet -MinimumVersion 2.8.5.201 -Force -Scope CurrentUser`(免管理員)。
- **測試執行環境**:所有測試在 **Windows PowerShell 5.1**(`powershell.exe`)執行,非 PS7(WebAdministration 僅 5.1 可用)。執行器 `tests\Invoke-Pester51.ps1` 會在 PS7 下自我轉呼 5.1。
- **Pester v5 作用域(關鍵)**:`Import-Module` 與 dot-source(`. .\_TestSite.ps1`)**必須放在 `BeforeAll` 內**,不可放在檔案頂層。放頂層只在「探索階段」執行,`BeforeAll`/`It`(執行階段)會找不到那些函式(`CommandNotFoundException`)。共用 setup 也放 `BeforeAll`;其定義對同一 `Describe` 的 `It`/`AfterAll` 可見。
- **測試提權對應**:**不需提權**的測試(`AutoSSL.Common.Tests.ps1`、`AutoSSL.Engine.Args.Tests.ps1`、`Get-WinAcme.Tests.ps1`、`AutoSSL.Wizard.Xaml.Tests.ps1`)用 `Invoke-Pester51.ps1`;**需提權**的測試(`AutoSSL.Iis*.Tests.ps1`、`AutoSSL.Engine.Mock.Tests.ps1`、精靈模擬冒煙、安裝包靜默安裝冒煙)用 `Run-Tests-Elevated.ps1`(會跳 UAC,由使用者核准)。
- **範圍外(不得實作)**:DNS-01、萬用字元、非 IIS、商業/內部 CA、集中管理儀表板。

---

### Task 0: 測試骨架與(自提權)執行器

建立 Pester v5 測試執行器、共用前置檢查、以及**自提權測試器**。環境事實(重要):此開發機的預設殼是 **PowerShell 7**,但 `WebAdministration` 只在 **Windows PowerShell 5.1** 可用,且建站台/憑證/排程需**系統管理員**。因此:(a)所有測試一律在 `powershell.exe`(5.1)執行,執行器偵測到 PS7 會自我轉呼 5.1;(b)需提權的測試透過 `Run-Tests-Elevated.ps1` 以 UAC 提權執行,結果寫檔供讀取;(c)Pester v5 以 `-Scope CurrentUser` 安裝(免管理員)。

**Files:**
- Create: `tests/_TestPrereqs.ps1`
- Create: `tests/Invoke-Pester51.ps1`(在 PS5.1 安裝並執行 Pester v5;不需 admin)
- Create: `tests/Run-Tests-Elevated.ps1`(自提權 UAC,跑需要 admin 的測試,結果寫 `tests/_elevated-results.txt`)
- Create: `tests/Smoke.Tests.ps1`

**Interfaces:**
- Produces:
  - `Assert-TestPrereqs`(丟出例外若非管理員或無 IIS)。
  - `Invoke-Pester51.ps1 -Path <p>`：確保在 PS5.1、安裝並用 Pester v5 執行 `<p>`;`exit` = 失敗數。**不需提權**的測試用它。
  - `Run-Tests-Elevated.ps1 -Path <p>`：未提權時以 `Start-Process -Verb RunAs -Wait` 自我提權(UAC 彈窗),提權後呼叫 `Invoke-Pester51.ps1`,輸出經 `Start-Transcript` 寫入 `tests/_elevated-results.txt`,父行程讀回並回傳 exit code。**需提權**的測試用它。

- [ ] **Step 1: 寫前置檢查腳本**

`tests/_TestPrereqs.ps1`:
```powershell
function Assert-TestPrereqs {
    $isAdmin = ([Security.Principal.WindowsPrincipal] `
        [Security.Principal.WindowsIdentity]::GetCurrent()
    ).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    if (-not $isAdmin) { throw '測試需以系統管理員身分執行(IIS/憑證/排程操作需提權)。' }

    $w3svc = Get-Service -Name W3SVC -ErrorAction SilentlyContinue
    if (-not $w3svc) { throw '找不到 IIS(W3SVC)。請先安裝 IIS 再測試。' }
    if ($w3svc.Status -ne 'Running') { Start-Service W3SVC }
}
```

- [ ] **Step 2: 寫 Pester v5 執行器(PS5.1 自我轉呼)**

`tests/Invoke-Pester51.ps1`:
```powershell
param([string]$Path = "$PSScriptRoot")
# WebAdministration 只在 Windows PowerShell 5.1 可用;若在 PS7 執行則轉呼 5.1
if ($PSVersionTable.PSVersion.Major -ge 6) {
    $ps = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
    & $ps -NoProfile -ExecutionPolicy Bypass -File $PSCommandPath -Path $Path
    exit $LASTEXITCODE
}
if (-not (Get-Module -ListAvailable -Name Pester | Where-Object { $_.Version -ge [version]'5.0.0' })) {
    Install-Module Pester -MinimumVersion 5.0.0 -Force -Scope CurrentUser -SkipPublisherCheck -AllowClobber
}
Import-Module Pester -MinimumVersion 5.0.0 -Force
$res = Invoke-Pester -Path $Path -Output Detailed -PassThru
exit ([int]$res.FailedCount)
```

- [ ] **Step 3: 寫自提權執行器**

`tests/Run-Tests-Elevated.ps1`:
```powershell
param([string]$Path = "$PSScriptRoot")
$results = Join-Path $PSScriptRoot '_elevated-results.txt'
$ps = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
$isAdmin = ([Security.Principal.WindowsPrincipal] `
    [Security.Principal.WindowsIdentity]::GetCurrent()
).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

if (-not $isAdmin) {
    if (Test-Path $results) { Remove-Item $results -Force }
    $p = Start-Process -FilePath $ps -Verb RunAs -Wait -PassThru -ArgumentList @(
        '-NoProfile','-ExecutionPolicy','Bypass','-File',"`"$PSCommandPath`"",'-Path',"`"$Path`"")
    Write-Host "== 提權測試輸出 ($results) =="
    if (Test-Path $results) { Get-Content $results }
    exit $p.ExitCode
}

# 已提權分支
Start-Transcript -Path $results -Force | Out-Null
$code = 1
try {
    . "$PSScriptRoot\_TestPrereqs.ps1"
    Assert-TestPrereqs
    & "$PSScriptRoot\Invoke-Pester51.ps1" -Path $Path
    $code = $LASTEXITCODE
} finally { Stop-Transcript | Out-Null }
exit $code
```
> 提權分支被 `powershell.exe`(5.1)以 `-File` 重新啟動,故 `Invoke-Pester51.ps1` 內不會再轉殼。UAC 彈窗由使用者核准。

- [ ] **Step 4: 寫冒煙測試**

`tests/Smoke.Tests.ps1`:
```powershell
Describe 'Smoke' {
    It 'Pester v5 可用' { (Get-Module Pester | Sort-Object Version -Descending | Select-Object -First 1).Version -ge [version]'5.0.0' | Should -BeTrue }
    It 'IIS 執行中' { (Get-Service W3SVC).Status | Should -Be 'Running' }
    It 'WebAdministration 於 PS5.1 可用' { Get-Module -ListAvailable -Name WebAdministration | Should -Not -BeNullOrEmpty }
}
```

- [ ] **Step 5: 執行,確認通過**

- 不需提權的自我檢查(Pester 安裝、轉殼):`pwsh` 或 `powershell.exe -File tests\Invoke-Pester51.ps1 -Path tests\Smoke.Tests.ps1`(其中「IIS 執行中」讀取服務狀態不需提權;若 `Get-Service` 因權限受限,改由下行提權執行)。
- 提權完整版(**會跳 UAC**):`powershell.exe -NoProfile -ExecutionPolicy Bypass -File tests\Run-Tests-Elevated.ps1 -Path tests\Smoke.Tests.ps1`
- Expected: Smoke 3 項 PASS(`_elevated-results.txt` 內含 Pester Detailed 輸出)。

- [ ] **Step 6: Commit**

```bash
git add tests/_TestPrereqs.ps1 tests/Invoke-Pester51.ps1 tests/Run-Tests-Elevated.ps1 tests/Smoke.Tests.ps1
git commit -m "test: add Pester v5 harness with self-elevating runner"
```

---

### Task 1: 共用模組(記錄 / 管理員檢查)

**Files:**
- Create: `src/AutoSSL.Common.psm1`
- Create: `tests/AutoSSL.Common.Tests.ps1`

**Interfaces:**
- Produces:
  - `Write-AutoSSLLog -Message <string> -Level <Info|Warn|Error>` → 回傳格式化字串 `"[yyyy-MM-dd HH:mm:ss] [LEVEL] msg"` 並寫入 `$script:AutoSSLLog`(供 UI 取用)。
  - `Test-IsAdmin` → `[bool]`。
  - `Get-AutoSSLLog` → 目前累積記錄字串。

- [ ] **Step 1: 寫失敗測試**

`tests/AutoSSL.Common.Tests.ps1`:
```powershell
Import-Module "$PSScriptRoot\..\src\AutoSSL.Common.psm1" -Force
Describe 'AutoSSL.Common' {
    It 'Write-AutoSSLLog 產生含等級的格式化行' {
        $line = Write-AutoSSLLog -Message 'hello' -Level Info
        $line | Should -Match '^\[\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}\] \[INFO\] hello$'
    }
    It 'Get-AutoSSLLog 累積訊息' {
        Clear-AutoSSLLog
        Write-AutoSSLLog -Message 'a' -Level Info | Out-Null
        Write-AutoSSLLog -Message 'b' -Level Warn | Out-Null
        (Get-AutoSSLLog) | Should -Match 'a'
        (Get-AutoSSLLog) | Should -Match 'b'
    }
    It 'Test-IsAdmin 回傳布林' { Test-IsAdmin | Should -BeOfType [bool] }
}
```

- [ ] **Step 2: 執行確認失敗**

Run: `powershell.exe -NoProfile -ExecutionPolicy Bypass -File tests\Invoke-Pester51.ps1 -Path tests\AutoSSL.Common.Tests.ps1`
Expected: FAIL(模組/函式不存在)。

- [ ] **Step 3: 實作模組**

`src/AutoSSL.Common.psm1`:
```powershell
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
```

- [ ] **Step 4: 執行確認通過**

Run: 同 Step 2。Expected: 3 項 PASS。

- [ ] **Step 5: Commit**

```bash
git add src/AutoSSL.Common.psm1 tests/AutoSSL.Common.Tests.ps1
git commit -m "feat: add common logging and admin-check module"
```

---

### Task 2: win-acme 參數建構器(純函式)

**Files:**
- Create: `src/AutoSSL.Engine.psm1`(先只放 `Build-WacsArguments`)
- Create: `tests/AutoSSL.Engine.Args.Tests.ps1`

**Interfaces:**
- Produces: `Build-WacsArguments -SiteId <int> -Hosts <string[]> -Email <string> [-AcceptTos]` → `[string[]]` 依序:`--target iis --siteid <id> --host <h1,h2> --emailaddress <email> --installation iis --store certificatestore [--accepttos]`。

- [ ] **Step 1: 寫失敗測試**

`tests/AutoSSL.Engine.Args.Tests.ps1`:
```powershell
Import-Module "$PSScriptRoot\..\src\AutoSSL.Engine.psm1" -Force
Describe 'Build-WacsArguments' {
    It '組出正確的非互動參數' {
        $a = Build-WacsArguments -SiteId 3 -Hosts @('a.com','b.com') -Email 'me@x.com' -AcceptTos
        $s = $a -join ' '
        $s | Should -Be '--target iis --siteid 3 --host a.com,b.com --emailaddress me@x.com --installation iis --store certificatestore --accepttos'
    }
    It '未同意 ToS 時不含 --accepttos' {
        (Build-WacsArguments -SiteId 1 -Hosts 'a.com' -Email 'e@x.com') -join ' ' |
            Should -Not -Match '--accepttos'
    }
    It '缺網域丟例外' {
        { Build-WacsArguments -SiteId 1 -Hosts @() -Email 'e@x.com' } | Should -Throw
    }
}
```

- [ ] **Step 2: 執行確認失敗**

Run: `powershell.exe -NoProfile -ExecutionPolicy Bypass -File tests\Invoke-Pester51.ps1 -Path tests\AutoSSL.Engine.Args.Tests.ps1` → FAIL。

- [ ] **Step 3: 實作**

`src/AutoSSL.Engine.psm1`:
```powershell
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
```

- [ ] **Step 4: 執行確認通過** → 3 項 PASS。

- [ ] **Step 5: Commit**

```bash
git add src/AutoSSL.Engine.psm1 tests/AutoSSL.Engine.Args.Tests.ps1
git commit -m "feat: add win-acme argument builder"
```

---

### Task 3: IIS 站台列舉與憑證資訊

**Files:**
- Create: `src/AutoSSL.Iis.psm1`
- Create: `tests/_TestSite.ps1`(建立/移除測試站台的輔助)
- Create: `tests/AutoSSL.Iis.Tests.ps1`

**Interfaces:**
- Produces:
  - `Get-AutoSSLSites` → `[pscustomobject]` 陣列,欄位:`Id<int>`,`Name<string>`,`Bindings<string[]>`,`HttpsHosts<string[]>`,`CertNotAfter<datetime?>`,`CertStatus<string>`(`None`/`Valid`/`Expiring`/`Expired`)。
  - `Get-SiteCertInfo -SiteName <string>` → `{Thumbprint,NotAfter,Status}` 或 `$null`。
- Consumes(測試):`New-AutoSSLTestSite`/`Remove-AutoSSLTestSite`(來自 `_TestSite.ps1`)。

- [ ] **Step 1: 寫測試站台輔助**

`tests/_TestSite.ps1`:
```powershell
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
```

- [ ] **Step 2: 寫失敗測試**

`tests/AutoSSL.Iis.Tests.ps1`:
```powershell
Describe 'AutoSSL.Iis' {
    BeforeAll {
        Import-Module "$PSScriptRoot\..\src\AutoSSL.Iis.psm1" -Force
        . "$PSScriptRoot\_TestSite.ps1"
        $script:site = New-AutoSSLTestSite
    }
    AfterAll  { Remove-AutoSSLTestSite }
    It '列出的站台包含測試站台且欄位齊全' {
        $sites = Get-AutoSSLSites
        $t = $sites | Where-Object Name -eq 'autossl-test'
        $t | Should -Not -BeNullOrEmpty
        $t.Id | Should -BeGreaterThan 0
        $t.PSObject.Properties.Name | Should -Contain 'CertStatus'
    }
    It '無憑證站台 CertStatus 為 None' {
        (Get-AutoSSLSites | Where-Object Name -eq 'autossl-test').CertStatus | Should -Be 'None'
    }
}
```

- [ ] **Step 3: 執行確認失敗** → FAIL。

- [ ] **Step 4: 實作**

`src/AutoSSL.Iis.psm1`:
```powershell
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
```

- [ ] **Step 5: 執行確認通過** → PASS。

- [ ] **Step 6: Commit**

```bash
git add src/AutoSSL.Iis.psm1 tests/_TestSite.ps1 tests/AutoSSL.Iis.Tests.ps1
git commit -m "feat: add IIS site enumeration and cert info"
```

---

### Task 4: HTTPS 繫結設定

**Files:**
- Modify: `src/AutoSSL.Iis.psm1`(新增 `Set-SiteHttpsBinding`)
- Create: `tests/AutoSSL.Iis.Binding.Tests.ps1`

**Interfaces:**
- Produces: `Set-SiteHttpsBinding -SiteName <string> -HostHeader <string> -Thumbprint <string> [-Port <int>=443]` → 建立/更新 443 SNI 繫結並套用 sslcert;回傳 `$true`。

- [ ] **Step 1: 寫失敗測試**

`tests/AutoSSL.Iis.Binding.Tests.ps1`:
```powershell
Describe 'Set-SiteHttpsBinding' {
    BeforeAll {
        Import-Module "$PSScriptRoot\..\src\AutoSSL.Iis.psm1" -Force
        . "$PSScriptRoot\_TestSite.ps1"
        $script:site = New-AutoSSLTestSite
        $script:cert = New-SelfSignedCertificate -DnsName 'autossl.test' `
            -CertStoreLocation Cert:\LocalMachine\My -FriendlyName 'AutoSSL-Mock'
    }
    AfterAll { Remove-AutoSSLTestSite }
    It '建立 https 繫結並套用憑證' {
        Set-SiteHttpsBinding -SiteName 'autossl-test' -HostHeader 'autossl.test' -Thumbprint $cert.Thumbprint |
            Should -BeTrue
        $ci = Get-SiteCertInfo -SiteName 'autossl-test'
        $ci.Thumbprint | Should -Be $cert.Thumbprint
    }
}
```

- [ ] **Step 2: 執行確認失敗** → FAIL。

- [ ] **Step 3: 實作(附加到 AutoSSL.Iis.psm1)**

```powershell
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
```
> 註:`New-WebBinding ... -SslFlags 1`(SNI)後,憑證需以 `hostnameport` 綁定。若目標環境不支援 SNI(舊系統),實作者可退回 `ipport=0.0.0.0:443`。

並更新 `Export-ModuleMember` 加入 `Set-SiteHttpsBinding`。

- [ ] **Step 4: 執行確認通過** → PASS。

- [ ] **Step 5: Commit**

```bash
git add src/AutoSSL.Iis.psm1 tests/AutoSSL.Iis.Binding.Tests.ps1
git commit -m "feat: add HTTPS binding setter"
```

---

### Task 5: 簽發流程(真實 + 模擬)

**Files:**
- Modify: `src/AutoSSL.Engine.psm1`(新增 `Invoke-AutoSSLIssuance`、`Register-AutoSSLRenewTask`)
- Create: `tests/AutoSSL.Engine.Mock.Tests.ps1`

**Interfaces:**
- Consumes:`Build-WacsArguments`(Task 2)、`Set-SiteHttpsBinding`(Task 4)、`Write-AutoSSLLog`(Task 1)。
- Produces:
  - `Invoke-AutoSSLIssuance -SiteId <int> -SiteName <string> -Hosts <string[]> -Email <string> [-AcceptTos] [-Mock] [-EnginePath <string>]` → `{Success<bool>,Thumbprint<string>,NotAfter<datetime>,Mock<bool>,Log<string>}`。
  - `Register-AutoSSLRenewTask [-EnginePath <string>] [-Mock]` → 建立每日排程工作 `AutoSSL-Renew`(模擬時指令為佔位);回傳工作名稱。

- [ ] **Step 1: 寫失敗測試**

`tests/AutoSSL.Engine.Mock.Tests.ps1`:
```powershell
Describe 'Invoke-AutoSSLIssuance -Mock' {
    BeforeAll {
        Import-Module "$PSScriptRoot\..\src\AutoSSL.Engine.psm1" -Force
        Import-Module "$PSScriptRoot\..\src\AutoSSL.Iis.psm1" -Force
        Import-Module "$PSScriptRoot\..\src\AutoSSL.Common.psm1" -Force
        . "$PSScriptRoot\_TestSite.ps1"
        $script:site = New-AutoSSLTestSite
    }
    AfterAll  {
        Remove-AutoSSLTestSite
        Unregister-ScheduledTask -TaskName 'AutoSSL-Renew' -Confirm:$false -ErrorAction SilentlyContinue
    }
    It '模擬簽發:產生自簽憑證、繫結、建立排程' {
        $r = Invoke-AutoSSLIssuance -SiteId $site.Id -SiteName 'autossl-test' `
                -Hosts 'autossl.test' -Email 'me@x.com' -AcceptTos -Mock
        $r.Success | Should -BeTrue
        $r.Mock    | Should -BeTrue
        (Get-SiteCertInfo -SiteName 'autossl-test').Thumbprint | Should -Be $r.Thumbprint
        Get-ScheduledTask -TaskName 'AutoSSL-Renew' -ErrorAction SilentlyContinue | Should -Not -BeNullOrEmpty
    }
}
```

- [ ] **Step 2: 執行確認失敗** → FAIL。

- [ ] **Step 3: 實作(附加到 AutoSSL.Engine.psm1)**

```powershell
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
```

- [ ] **Step 4: 執行確認通過** → PASS。

- [ ] **Step 5: Commit**

```bash
git add src/AutoSSL.Engine.psm1 tests/AutoSSL.Engine.Mock.Tests.ps1
git commit -m "feat: add issuance flow with mock and renew task"
```

---

### Task 6: 內嵌 win-acme(下載 + 校驗)

**Files:**
- Create: `tools/Get-WinAcme.ps1`
- Create: `tests/Get-WinAcme.Tests.ps1`

**Interfaces:**
- Produces: `tools/Get-WinAcme.ps1 [-Destination <path>=..\engine]` → 下載最新 win-acme(x64,trimmed/pluggable),解壓到 `engine\`,驗證 `wacs.exe` 存在且可執行;回傳 `engine\wacs.exe` 路徑。

- [ ] **Step 1: 寫下載腳本**

`tools/Get-WinAcme.ps1`:
```powershell
param([string]$Destination = (Join-Path $PSScriptRoot '..\engine'))
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$rel = Invoke-RestMethod 'https://api.github.com/repos/win-acme/win-acme/releases/latest' -Headers @{ 'User-Agent'='AutoSSL' }
$asset = $rel.assets | Where-Object { $_.name -match 'x64.*trimmed.*\.zip$' -or $_.name -match 'x64.*pluggable.*\.zip$' } | Select-Object -First 1
if (-not $asset) { $asset = $rel.assets | Where-Object name -match 'x64.*\.zip$' | Select-Object -First 1 }
if (-not $asset) { throw '找不到 win-acme x64 zip 資產。' }
$zip = Join-Path $env:TEMP $asset.name
Invoke-WebRequest $asset.browser_download_url -OutFile $zip -UseBasicParsing
New-Item -ItemType Directory -Path $Destination -Force | Out-Null
Expand-Archive -Path $zip -DestinationPath $Destination -Force
$wacs = Join-Path $Destination 'wacs.exe'
if (-not (Test-Path $wacs)) { throw "解壓後找不到 wacs.exe 於 $Destination" }
Write-Host "win-acme 已就緒: $wacs (版本 $($rel.tag_name))"
return $wacs
```

- [ ] **Step 2: 寫測試**

`tests/Get-WinAcme.Tests.ps1`:
```powershell
Describe 'Get-WinAcme' {
    It '下載並取得可執行的 wacs.exe' {
        $dest = Join-Path $env:TEMP 'autossl-engine-test'
        $wacs = & "$PSScriptRoot\..\tools\Get-WinAcme.ps1" -Destination $dest
        Test-Path $wacs | Should -BeTrue
        (& $wacs --version) 2>&1 | Out-String | Should -Match 'win-acme'
        Remove-Item $dest -Recurse -Force -ErrorAction SilentlyContinue
    }
}
```

- [ ] **Step 3: 執行確認通過**

Run: `powershell.exe -NoProfile -ExecutionPolicy Bypass -File tests\Invoke-Pester51.ps1 -Path tests\Get-WinAcme.Tests.ps1`
Expected: PASS(需網路)。

- [ ] **Step 4: Commit**

```bash
git add tools/Get-WinAcme.ps1 tests/Get-WinAcme.Tests.ps1
git commit -m "feat: add win-acme download/bundling script"
```

---

### Task 7: WPF 精靈 UI(三步驟)

**Files:**
- Create: `src/AutoSSL.Window.xaml`
- Create: `src/AutoSSL.Wizard.ps1`
- Create: `tests/AutoSSL.Wizard.Xaml.Tests.ps1`

**Interfaces:**
- Consumes:`Get-AutoSSLSites`、`Invoke-AutoSSLIssuance`、`Write-AutoSSLLog`/`Get-AutoSSLLog`、`Test-IsAdmin`。
- Produces:`AutoSSL.Wizard.ps1 [-Mock] [-ValidateXaml]`。`-ValidateXaml` 載入 XAML、確認所有具名元件解析成功後回傳 exit 0(不顯示視窗),供測試。

- [ ] **Step 1: 寫 XAML**

`src/AutoSSL.Window.xaml`(三個 Grid 分頁,以可見性切換):
```xml
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="AutoSSL for IIS — 憑證自動更新精靈" Height="520" Width="640"
        WindowStartupLocation="CenterScreen">
  <Grid Margin="16">
    <Grid.RowDefinitions><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>

    <!-- Step 1: 選站台 -->
    <StackPanel x:Name="Step1" Grid.Row="0">
      <TextBlock Text="步驟 1／3：選擇 IIS 站台" FontSize="18" FontWeight="Bold" Margin="0,0,0,8"/>
      <DataGrid x:Name="SitesGrid" AutoGenerateColumns="False" IsReadOnly="True" Height="360" SelectionMode="Single">
        <DataGrid.Columns>
          <DataGridTextColumn Header="站台" Binding="{Binding Name}" Width="160"/>
          <DataGridTextColumn Header="繫結" Binding="{Binding BindingsText}" Width="220"/>
          <DataGridTextColumn Header="憑證狀態" Binding="{Binding CertStatus}" Width="90"/>
          <DataGridTextColumn Header="到期" Binding="{Binding CertNotAfter}" Width="120"/>
        </DataGrid.Columns>
      </DataGrid>
    </StackPanel>

    <!-- Step 2: 填資料 -->
    <StackPanel x:Name="Step2" Grid.Row="0" Visibility="Collapsed">
      <TextBlock Text="步驟 2／3：憑證資訊" FontSize="18" FontWeight="Bold" Margin="0,0,0,8"/>
      <TextBlock Text="網域(多個以逗號分隔):"/>
      <TextBox x:Name="HostsBox" Margin="0,4,0,12"/>
      <TextBlock Text="聯絡 Email:"/>
      <TextBox x:Name="EmailBox" Margin="0,4,0,12"/>
      <CheckBox x:Name="TosCheck" Content="我同意 Let's Encrypt 服務條款"/>
      <TextBlock x:Name="ValidationMsg" Foreground="Red" Margin="0,8,0,0"/>
    </StackPanel>

    <!-- Step 3: 執行/結果 -->
    <StackPanel x:Name="Step3" Grid.Row="0" Visibility="Collapsed">
      <TextBlock Text="步驟 3／3：執行" FontSize="18" FontWeight="Bold" Margin="0,0,0,8"/>
      <TextBox x:Name="LogBox" Height="380" IsReadOnly="True" VerticalScrollBarVisibility="Auto"
               TextWrapping="Wrap" FontFamily="Consolas"/>
    </StackPanel>

    <!-- 導覽列 -->
    <StackPanel Grid.Row="1" Orientation="Horizontal" HorizontalAlignment="Right" Margin="0,12,0,0">
      <Button x:Name="BackBtn"  Content="上一步" Width="90" Margin="0,0,8,0" IsEnabled="False"/>
      <Button x:Name="NextBtn"  Content="下一步" Width="90"/>
    </StackPanel>
  </Grid>
</Window>
```

- [ ] **Step 2: 寫精靈邏輯**

`src/AutoSSL.Wizard.ps1`:
```powershell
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
```

- [ ] **Step 3: 寫 XAML 驗證測試**

`tests/AutoSSL.Wizard.Xaml.Tests.ps1`:
```powershell
Describe 'Wizard XAML' {
    It '所有具名元件可解析(-ValidateXaml 回傳 0)' {
        $ps = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
        & $ps -NoProfile -ExecutionPolicy Bypass -STA -File "$PSScriptRoot\..\src\AutoSSL.Wizard.ps1" -ValidateXaml
        $LASTEXITCODE | Should -Be 0
    }
}
```

- [ ] **Step 4: 執行確認通過** → PASS。

- [ ] **Step 5: 手動冒煙(模擬全流程)**

Run(**系統管理員**,先確保測試站台存在):
```powershell
. tests\_TestSite.ps1; New-AutoSSLTestSite | Out-Null
$ps = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
& $ps -NoProfile -ExecutionPolicy Bypass -STA -File src\AutoSSL.Wizard.ps1 -Mock
```
Expected: 視窗出現 → 選 `autossl-test` → 下一步 → 填 `autossl.test` / email / 勾 ToS → 開始簽發 → 記錄顯示 ✅ 完成。之後 `Remove-AutoSSLTestSite`。

- [ ] **Step 6: Commit**

```bash
git add src/AutoSSL.Window.xaml src/AutoSSL.Wizard.ps1 tests/AutoSSL.Wizard.Xaml.Tests.ps1
git commit -m "feat: add WPF wizard UI (3-step)"
```

---

### Task 8: 啟動器(PS 5.1 + STA + 提權)

**Files:**
- Create: `src/AutoSSL.cmd`

**Interfaces:**
- Produces:`AutoSSL.cmd [/validate]` → 以系統管理員、Windows PowerShell 5.1、STA 啟動 `AutoSSL.Wizard.ps1`。`/validate` 傳 `-ValidateXaml`。

- [ ] **Step 1: 寫啟動器**

`src/AutoSSL.cmd`:
```bat
@echo off
setlocal
set "PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
set "WIZ=%~dp0AutoSSL.Wizard.ps1"
set "EXTRA="
if /I "%~1"=="/validate" set "EXTRA=-ValidateXaml"

net session >nul 2>&1
if %errorlevel% NEQ 0 (
  "%PS%" -NoProfile -ExecutionPolicy Bypass -Command "Start-Process -FilePath '%PS%' -Verb RunAs -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-STA','-File','%WIZ%','%EXTRA%'"
  goto :eof
)
"%PS%" -NoProfile -ExecutionPolicy Bypass -STA -File "%WIZ%" %EXTRA%
```
> 註:`%EXTRA%` 為空時 PowerShell 會忽略尾端空字串參數;若目標環境有疑慮,實作者可改為條件分支避免傳空參數。

- [ ] **Step 2: 冒煙測試(validate 路徑)**

Run(一般權限即可,因 /validate 不需 IIS 變更;若已是管理員會直接跑):
```cmd
src\AutoSSL.cmd /validate
```
Expected: 出現「XAML 驗證通過」(或提權後於新視窗顯示)。手動確認無誤。

- [ ] **Step 3: Commit**

```bash
git add src/AutoSSL.cmd
git commit -m "feat: add elevated STA launcher (PS 5.1)"
```

---

### Task 9: Inno Setup 封裝

**Files:**
- Create: `installer/AutoSSL.iss`
- Create: `installer/Build-Installer.ps1`

**Interfaces:**
- Consumes:`src\*`、`engine\wacs.exe`(Task 6 產出)。
- Produces:`installer/Output/AutoSSL-Setup.exe`。安裝到 `C:\Program Files\AutoSSL-IIS\`,建立開始功能表捷徑指向 `AutoSSL.cmd`,`RequestExecutionLevel admin`,結束可勾「立即執行」。

- [ ] **Step 1: 寫 Inno Setup 腳本**

`installer/AutoSSL.iss`:
```ini
[Setup]
AppName=AutoSSL for IIS — 憑證自動更新精靈
AppVersion=1.0.0
DefaultDirName={autopf}\AutoSSL-IIS
DefaultGroupName=AutoSSL for IIS
DisableProgramGroupPage=yes
OutputDir=Output
OutputBaseFilename=AutoSSL-Setup
Compression=lzma2
SolidCompression=yes
ArchitecturesInstallIn64BitMode=x64compatible
PrivilegesRequired=admin

[Files]
Source: "..\src\*";    DestDir: "{app}"; Flags: recursesubdirs ignoreversion
Source: "..\engine\*"; DestDir: "{app}\engine"; Flags: recursesubdirs ignoreversion

[Icons]
Name: "{group}\AutoSSL for IIS 精靈"; Filename: "{app}\AutoSSL.cmd"; WorkingDir: "{app}"
Name: "{group}\解除安裝";           Filename: "{uninstallexe}"

[Run]
Filename: "{app}\AutoSSL.cmd"; Description: "立即執行 AutoSSL 精靈"; Flags: postinstall skipifsilent nowait
```

- [ ] **Step 2: 寫建置腳本(確保 ISCC 存在並編譯)**

`installer/Build-Installer.ps1`:
```powershell
$ErrorActionPreference = 'Stop'
$isccPaths = @(
    "$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe",
    "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe",
    "$env:ProgramFiles\Inno Setup 6\ISCC.exe"
)
$iscc = (Get-Command ISCC.exe -ErrorAction SilentlyContinue).Source
if (-not $iscc) { $iscc = $isccPaths | Where-Object { Test-Path $_ } | Select-Object -First 1 }
if (-not $iscc) {
    # 用 winget 安裝 Inno Setup(每使用者、免管理員;下載自官方 GitHub release)
    winget install --id JRSoftware.InnoSetup -e --silent --accept-package-agreements --accept-source-agreements | Out-Null
    $iscc = $isccPaths | Where-Object { Test-Path $_ } | Select-Object -First 1
}
if (-not $iscc) { throw '找不到也無法安裝 Inno Setup(ISCC.exe)。請先手動安裝 Inno Setup 6。' }
if (-not (Test-Path (Join-Path $PSScriptRoot '..\engine\wacs.exe'))) {
    throw '缺少 engine\wacs.exe,請先執行 tools\Get-WinAcme.ps1。'
}
& $iscc (Join-Path $PSScriptRoot 'AutoSSL.iss')
if ($LASTEXITCODE -ne 0) { throw 'Inno Setup 編譯失敗。' }
$out = Join-Path $PSScriptRoot 'Output\AutoSSL-Setup.exe'
if (-not (Test-Path $out)) { throw "找不到輸出 $out" }
Write-Host "安裝包已產生:$out"
```

- [ ] **Step 3: 建置並驗證(需先跑 Task 6 取得 engine)**

Run:
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tools\Get-WinAcme.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File installer\Build-Installer.ps1
```
Expected: `installer\Output\AutoSSL-Setup.exe` 存在。

- [ ] **Step 4: 靜默安裝冒煙測試**

Run(系統管理員):
```powershell
$dir = Join-Path $env:TEMP 'autossl-install-test'
Start-Process installer\Output\AutoSSL-Setup.exe -ArgumentList "/VERYSILENT","/DIR=`"$dir`"","/NORESTART" -Wait
Test-Path (Join-Path $dir 'AutoSSL.cmd') | Out-Host
Test-Path (Join-Path $dir 'engine\wacs.exe') | Out-Host
# 清理:於「設定 > 應用程式」或執行 unins000.exe /VERYSILENT
Start-Process (Join-Path $dir 'unins000.exe') -ArgumentList '/VERYSILENT' -Wait
```
Expected: 兩個 `Test-Path` 皆 True。

- [ ] **Step 5: Commit**

```bash
git add installer/AutoSSL.iss installer/Build-Installer.ps1
git commit -m "feat: add Inno Setup packaging"
```

---

### Task 10: 文件(繁中使用手冊 + 通用部署指南)

**Files:**
- Create: `docs/使用手冊.md`
- Create: `docs/部署指南.md`
- Create: `README.md`

**Interfaces:** 無程式介面;內容需涵蓋前置需求、安裝、精靈三步驟、HTTP-01 前置(80 埠對外可達、網域須解析到本機)、續期驗證方式、疑難排解、範圍限制。

- [ ] **Step 1: 寫使用手冊**

`docs/使用手冊.md` 需包含:
- 系統需求:Windows Server 2016+/Win10+、已安裝 IIS、系統管理員權限。
- 安裝:執行 `AutoSSL-Setup.exe` → 完成後從開始功能表開啟「AutoSSL for IIS 精靈」。
- 使用三步驟(選站台 / 填網域+Email+ToS / 開始簽發)。
- 完成後驗證:`工作排程器` 中應有 `AutoSSL-Renew`;`certlm.msc` 可見憑證;瀏覽器以 https 開啟站台。

- [ ] **Step 2: 寫部署指南**

`docs/部署指南.md` 需包含:
- **HTTP-01 前置條件**:網域 DNS A 記錄指向該伺服器公開 IP;防火牆/NAT 開放 **80 埠**由網際網路可達(ACME 驗證用);IIS 該站台有對應 host 的 80 繫結。
- 驗證失敗排查表:80 不可達 / 網域未解析 / 站台繫結不符 / Rate limit。
- 續期原理:排程工作每日 03:00 執行 `wacs.exe --renew`,到期前 ~30 天自動換發並更新 IIS 繫結。
- 範圍限制:純內網不可達站台需改用 DNS-01(本版不支援)。

- [ ] **Step 3: 寫 README**

`README.md`:專案總覽、建置步驟(`tools\Get-WinAcme.ps1` → `installer\Build-Installer.ps1`)、測試步驟(不需提權用 `tests\Invoke-Pester51.ps1`、需提權用 `tests\Run-Tests-Elevated.ps1`,均在 PS5.1)、目錄結構、授權(win-acme Apache-2.0)。

- [ ] **Step 4: Commit**

```bash
git add docs/使用手冊.md docs/部署指南.md README.md
git commit -m "docs: add user manual, deployment guide, and README"
```

---

## Self-Review

**Spec coverage:**
- §3 三層架構 → Task 5/6(引擎)、Task 7(精靈)、Task 9(封裝)✅
- §4 相容性(PS5.1/STA/admin)→ Global Constraints + Task 7 驗證 + Task 8 啟動器 ✅
- §5 精靈三步驟 → Task 7 ✅
- §6 win-acme 指令 → Task 2(參數)+ Task 5(執行)✅
- §7 自簽/模擬測試 → Task 5 `-Mock` + Task 3/4 測試站台 ✅
- §8 錯誤處理 → Task 5(引擎失敗記錄)、Task 7(輸入驗證)、Task 8(提權)✅
- §9 交付物 → Task 9(setup.exe)+ Task 10(文件)+ 各任務原始碼 ✅
- §10 範圍外 → Global Constraints 明列不實作 ✅

**Placeholder scan:** 各步驟均含實際程式碼與可執行指令,無 TBD/TODO。✅

**Type consistency:** `Invoke-AutoSSLIssuance` 回傳 `{Success,Thumbprint,NotAfter,Mock,Log}` — Task 5 定義、Task 7 使用一致;`Set-SiteHttpsBinding(-SiteName,-HostHeader,-Thumbprint)` — Task 4 定義、Task 5 使用一致;`Get-AutoSSLSites` 欄位(`Id,Name,Bindings,HttpsHosts,CertNotAfter,CertStatus`)— Task 3 定義、Task 7 使用一致。✅

**Note on ordering:** Task 6(取得 engine)為 Task 9 建置的前置,但非 Task 5 模擬測試的前置(`-Mock` 不需 wacs.exe)。真實(非模擬)簽發需 Task 6 完成。
