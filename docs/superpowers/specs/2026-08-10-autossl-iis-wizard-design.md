# AutoSSL for IIS — 憑證自動更新精靈｜設計規格

- 日期：2026-08-10
- 狀態：設計定案，待使用者複審
- 專案位置：`C:\Users\User\autossl-iis-wizard\`

## 1. 目標與問題

在 Windows / IIS 伺服器上，HTTPS 憑證(Let's Encrypt，90 天效期)需要定期換發並重新繫結，手動做容易忘記、易出錯。本產品提供一個**交給最終使用者、拿到就能用的 turnkey 安裝包**：使用者在自己的 IIS 伺服器執行 `setup.exe`，用精靈填三項資訊即可完成憑證簽發、繫結與**每日自動續期**，之後全自動。

**通用**：不綁定任何特定站台或專案，適用任何 IIS 站台。

## 2. 使用者與情境

- **最終使用者**：在自己的 Windows Server 上跑 IIS 網站的管理員，可能不熟命令列。
- **情境**：拿到 `setup.exe` → 執行 → 精靈列出本機 IIS 站台 → 選站台、填網域與 Email → 完成。之後憑證到期前自動換新，無需再操作。

## 3. 架構(三層)

```
setup.exe (Inno Setup 封裝)
  └─ 安裝到 C:\Program Files\AutoSSL-IIS\
       ├─ engine\wacs.exe (+ win-acme 檔案)      ← 引擎層：實際簽發/繫結/續期
       ├─ AutoSSL.Wizard.ps1                     ← 精靈層：WPF UI，收集輸入、呼叫引擎
       ├─ Invoke-AutoSSL.ps1                     ← 引擎轉接器：組 win-acme 參數並執行
       └─ AutoSSL.cmd                            ← 啟動器：以 PS 5.1 + STA 啟動精靈
```

- **引擎層 — win-acme (`wacs.exe`)**：內嵌進安裝包。Apache-2.0 授權，可自由散布；原生支援 IIS、Let's Encrypt、HTTP-01 驗證，並自動建立 Windows 排程工作做續期。所有重活由它完成。
- **精靈層 — PowerShell + WPF**：GUI 三步驟(選站台 → 填網域/Email → 執行並看結果)。以 XAML 定義畫面，`Add-Type -AssemblyName PresentationFramework` 載入。
- **轉接層 — `Invoke-AutoSSL.ps1`**：把精靈收集到的參數轉成 `wacs.exe` 的非互動(unattended)指令並執行、擷取輸出。含 `-Mock` 開關供本機測試。
- **封裝層 — Inno Setup**：把上述全部打包成單一 `setup.exe`，安裝後可選擇立即啟動精靈。

## 4. 相容性目標(重要)

- **執行環境：Windows PowerShell 5.1**(Win Server 2016+/Win10+ 內建，**不假設有 PowerShell 7**)。
- **WPF 需要 STA**：啟動器用 `powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -File AutoSSL.Wizard.ps1`。
- **權限**：需系統管理員(操作 IIS 繫結、憑證存放區、排程工作)。安裝包與啟動器要求 UAC 提權。
- **IIS 操作**：優先用 `IISAdministration` 模組，退回 `WebAdministration`；再退回 `netsh`/`appcmd` 作為保底。
- **.NET**：僅依賴每台現代 Windows 內建的 .NET Framework(WPF 用)。不需 .NET SDK / VS。

## 5. 精靈流程(元件行為)

**步驟 1 — 選站台**
- 列出本機 IIS 站台(名稱、繫結、目前憑證到期日/狀態)。
- 使用者選一個站台。

**步驟 2 — 填資料**
- 網域(host，支援多個以逗號分隔；預設帶入該站台既有 host 繫結)。
- 聯絡 Email(Let's Encrypt 帳號 / 到期通知)。
- 勾選同意 Let's Encrypt 服務條款(ToS)。
- 基本驗證：網域格式、Email 格式、至少一個網域。

**步驟 3 — 執行並顯示結果**
- 轉接器組出 `wacs.exe` 指令並執行，輸出即時串流到記錄框。
- 成功：顯示憑證主體/效期、已繫結的站台與 443 繫結、已建立的續期排程工作。
- 失敗：顯示錯誤摘要 + 記錄檔位置 + 常見原因提示(80 埠不可達、網域未解析到本機、防火牆等)。

## 6. 引擎轉接器 — win-acme 指令

**正式(向 Let's Encrypt 簽發)**：
```
wacs.exe --target iis --siteid <ID> --host <domains> ^
         --emailaddress <email> --accepttos ^
         --installation iis --store certificatestore
```
- `--target iis --siteid`：以 IIS 站台為憑證來源。
- HTTP-01 驗證用 win-acme 預設(selfhosting/filesystem，自動處理 `/.well-known/acme-challenge`)。
- `--installation iis`：把憑證安裝並繫結到 IIS。
- **排程工作**：win-acme 於非互動模式首次成功執行後會自動建立每日續期排程工作。實作時依所打包的 win-acme 版本文件核對確切參數；若該版本需明確旗標才建立排程，於轉接器補上(不寫死可能過時的旗標)。

**驗證方式**：預設 **HTTP-01**(零設定，需該站台 80 埠對外可達)。DNS-01 / 萬用字元列為未來延伸(見 §10)。

**續期機制**：win-acme 建立名為 `win-acme renew (acme-v02.api.letsencrypt.org)` 的排程工作，每日執行 `wacs.exe --renew`；憑證接近到期時自動換發並更新 IIS 繫結。精靈本身不需常駐。

## 7. 本機測試策略(自簽/模擬)

本機無對外網域，無法對真實 Let's Encrypt 簽發。採**模擬**驗證機制與 UI：

- 轉接器 `-Mock` 模式：**不**呼叫真實 LE，改為
  1. `New-SelfSignedCertificate` 產一張測試憑證，放入 `Cert:\LocalMachine\My`，
  2. 繫結到測試站台的 443(`New-IISSiteBinding`/`netsh http add sslcert`)，
  3. 註冊一個測試排程工作(指向 `wacs.exe --renew` 的等效佔位)，
  以此證明「憑證 → 繫結 → 排程」整條鏈路成立。
- **真實可驗證的部分**(非模擬)：IIS 站台列舉、站台選取、既有繫結/到期日讀取、WPF UI 互動、排程工作建立與查詢、443 繫結更新。
- **測試場**：於本機 IIS 新增測試站台 `autossl-test`(獨立站台，不動使用者現有站台),測完可移除。
- **不在本機驗證**:對公開 CA 的真實簽發 — 留待有對外網域的目標伺服器(依部署指南)執行。

## 8. 錯誤處理

- 未以系統管理員執行 → 啟動時偵測並提示提權。
- 找不到 IIS(W3SVC 未安裝)→ 明確告知需先安裝 IIS。
- win-acme 執行失敗 → 保留其記錄檔路徑並在 UI 顯示；常見 HTTP-01 失敗原因清單。
- 網路/下載(僅建置期抓 win-acme)失敗 → 建置腳本重試 + 校驗雜湊。

## 9. 交付物

1. `setup.exe` — 可交付的單一安裝包。
2. 精靈原始碼(`src\`：`AutoSSL.Wizard.ps1`、`Invoke-AutoSSL.ps1`、XAML、`AutoSSL.cmd`)。
3. Inno Setup 腳本(`installer\AutoSSL.iss`)。
4. win-acme 設定範本。
5. **繁體中文使用手冊 + 通用部署指南**(最終使用者 & 部署到任意 IIS 伺服器)。

## 10. 範圍外(YAGNI，本期不做)

- DNS-01 / 萬用字元憑證(未來延伸；內網不可達站台才需要)。
- 非 IIS(Apache/Nginx)支援。
- 多 CA / 商業 CA / 內部 AD CS。
- 憑證管理儀表板、集中管理多台伺服器。
- 憑證匯出 / PFX 密碼管理 UI。

## 11. 假設與待確認

- **假設**:最終使用者的站台走 HTTP-01(80 埠對外可達)。若客戶為純內網，需另做 DNS-01(範圍外)。
- **假設**:目標機器為 Windows Server 2016+ 且已安裝並執行 IIS。
- **待確認**:安裝路徑 `C:\Program Files\AutoSSL-IIS\` 是否可接受。
- **待確認**:產品/精靈的顯示名稱(暫定「AutoSSL for IIS — 憑證自動更新精靈」)。
```
