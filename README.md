# AutoSSL for IIS — 憑證自動更新精靈

給 IIS 伺服器管理者的 turnkey 安裝包：在自己的 IIS 伺服器上執行一個安裝檔，透過 3 步驟精靈畫面即可完成 Let's Encrypt 憑證的申請、繫結到指定站台，並自動建立每日排程持續自動續期 — 全程不需手動下指令或撰寫腳本。

## 專案總覽

本專案由三層組成：

- **引擎層**(`engine\`，建置時產生，未進版控)：內嵌 [win-acme](https://github.com/win-acme/win-acme)(`wacs.exe`)。實際的憑證簽發、驗證(HTTP-01)、IIS 繫結，皆由它完成。續期**排程**則由精靈自行建立(呼叫時帶 `--notaskscheduler` 抑制 win-acme 自建的那份)，以確保系統上只有一個續期工作。
- **核心與精靈層**(`src\`)：PowerShell 模組(站台列舉、憑證資訊、HTTPS 繫結、win-acme 參數組建與呼叫、續期排程註冊)，以及一個 WPF 撰寫的 3 步驟精靈 UI。
- **封裝層**(`installer\`)：以 Inno Setup 把上述兩層打包成單一 `AutoSSL-Setup.exe` 安裝檔。

精靈使用流程與部署前置條件，請見〈[docs/使用手冊.md](docs/使用手冊.md)〉與〈[docs/部署指南.md](docs/部署指南.md)〉。

## 功能特色

- 一鍵安裝：Inno Setup 產出的 `AutoSSL-Setup.exe`，安裝路徑固定為 `C:\Program Files\AutoSSL-IIS\`，需系統管理員權限。
- 3 步驟精靈：選擇 IIS 站台 → 填寫網域(可多個)/聯絡 Email/勾選 Let's Encrypt 服務條款 → 一鍵簽發並自動繫結到站台的 443。
- 內建 win-acme 引擎，預設以 HTTP-01 方式驗證網域。
- 簽發成功後自動建立每日執行的 Windows 工作排程 `AutoSSL-Renew`(每日 03:00 執行 `wacs.exe --renew --verbose`)，到期前約 30 天內自動換發並更新 IIS 繫結。
- 開始功能表捷徑透過 `AutoSSL.vbs`(以 wscript 無視窗執行)ShellExecute PowerShell，以**隱藏主控台 + UAC 提權**方式啟動精靈 —— 全程不會出現 cmd/主控台視窗,只有 UAC 與 GUI。精靈在 Windows PowerShell 5.1 的 STA 模式下執行,以相容 `WebAdministration` 與 WPF(`PresentationFramework`)模組。另附 `AutoSSL.cmd` 作為命令列/`/validate` 用途的替代啟動器。

## 目錄結構

```
autossl-iis-wizard/
├── src/                       # 核心程式：PowerShell 模組 + WPF 精靈 + 啟動器
│   ├── AutoSSL.Common.psm1        # 共用記錄檔與 Test-IsAdmin
│   ├── AutoSSL.Iis.psm1           # IIS 站台列舉、憑證資訊查詢、HTTPS 繫結設定
│   ├── AutoSSL.Engine.psm1        # win-acme 參數組建、簽發流程、續期排程註冊
│   ├── AutoSSL.Window.xaml        # 精靈 UI(3 步驟畫面)
│   ├── AutoSSL.Wizard.ps1         # 精靈進入點(載入模組、繫結 UI 事件)
│   ├── AutoSSL.vbs                # 開始功能表捷徑啟動器(wscript 無視窗 → 隱藏+UAC 提權跑精靈,無 cmd 視窗)
│   └── AutoSSL.cmd                # 命令列/`/validate` 用的替代啟動器(PS 5.1 STA + UAC)
├── engine/                    # 內建 win-acme；由 tools\Get-WinAcme.ps1 於建置時產生，未進版控
├── installer/
│   ├── AutoSSL.iss                # Inno Setup 封裝腳本
│   ├── Build-Installer.ps1        # 建置安裝包的入口腳本
│   └── Output/                    # 產出的 AutoSSL-Setup.exe，未進版控
├── tools/
│   └── Get-WinAcme.ps1        # 抓取 GitHub 上 win-acme 最新版 release 並解壓到 engine\
├── tests/                     # Pester 5 測試(區分「不需提權」與「需提權」兩類)
└── docs/
    ├── 使用手冊.md             # 終端使用者操作說明
    └── 部署指南.md             # 部署前置條件、疑難排解、續期原理、範圍限制
```

## 建置方式(From Source)

需求：Windows，且需使用 **Windows PowerShell 5.1**(非 PowerShell 7；`WebAdministration`、WPF 等模組僅在 5.1 下可靠可用)。

1. 下載並放置 win-acme 引擎到 `engine\`：

   ```powershell
   powershell -File tools\Get-WinAcme.ps1
   ```

   此腳本會向 GitHub 查詢 win-acme 最新 release、下載對應 x64 版本並解壓到 `engine\`。

2. 產出安裝包：

   ```powershell
   powershell -File installer\Build-Installer.ps1
   ```

   此腳本會自動偵測本機是否已安裝 Inno Setup 6(`ISCC.exe`)；找不到時會透過 `winget` 自動安裝。編譯完成後，安裝檔輸出至 `installer\Output\AutoSSL-Setup.exe`。執行前請確認 `engine\wacs.exe` 已存在(即先完成步驟 1)。

## 測試方式

所有測試以 Pester 5(pin 在 5.x)撰寫，且皆需在 **Windows PowerShell 5.1** 下執行(部分測試相依 `WebAdministration` 模組)：

- **不需系統管理員權限**的測試：

  ```powershell
  powershell -File tests\Invoke-Pester51.ps1
  ```

- **需系統管理員權限**的測試(牽涉建立測試站台、操作 IIS 繫結與電腦憑證存放區)：

  ```powershell
  powershell -File tests\Run-Tests-Elevated.ps1
  ```

  此腳本會自行偵測目前是否已提權；若未提權，會跳出 UAC 提示，提權後自動在子行程中重新執行測試。

若在 PowerShell 7(`pwsh`)下呼叫以上兩支腳本，腳本本身會偵測版本並自動轉呼 Windows PowerShell 5.1 執行，不需手動切換視窗。

## 使用文件

- 系統需求、安裝步驟、精靈三步驟操作、安裝後驗證：〈[docs/使用手冊.md](docs/使用手冊.md)〉
- HTTP-01 部署前置條件、驗證失敗疑難排解、續期原理、範圍限制：〈[docs/部署指南.md](docs/部署指南.md)〉

## 授權(License)

本安裝包內建的憑證簽發引擎 **win-acme** 採用 **Apache License 2.0** 授權，允許自由散布；原始碼與完整授權條文請見 [github.com/win-acme/win-acme](https://github.com/win-acme/win-acme)。本專案僅在建置時下載並打包官方發布的 win-acme 執行檔(`tools\Get-WinAcme.ps1`)，未修改其原始碼。
