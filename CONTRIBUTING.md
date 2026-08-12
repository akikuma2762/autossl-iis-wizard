# 貢獻指南 (Contributing)

歡迎為 **AutoSSL for IIS — 憑證自動更新精靈** 貢獻!本專案採 **Fork + Pull Request** 的開源協作模式。請先花兩分鐘讀完本文件。

## 協作模式:Fork + PR

你**不需要**、通常也**不會**擁有本 repo 的寫入權。請用 fork 流程:

1. **Fork** 本 repo 到你自己的 GitHub 帳號(repo 右上角 `Fork`)。
2. **Clone 你的 fork**:
   ```bash
   git clone https://github.com/<你的帳號>/autossl-iis-wizard.git
   cd autossl-iis-wizard
   ```
3. (建議)把上游設為 `upstream`,方便同步:
   ```bash
   git remote add upstream https://github.com/akikuma2762/autossl-iis-wizard.git
   git fetch upstream
   ```
4. **開一個分支**(不要直接在 `master` 上改):
   ```bash
   git checkout -b fix/描述性名稱     # 或 feature/... docs/... test/...
   ```
5. 修改、提交(見下方 commit 慣例)、推到**你的 fork**:
   ```bash
   git push -u origin fix/描述性名稱
   ```
6. 回到 GitHub,從你的分支 **開 Pull Request** 到 `akikuma2762/autossl-iis-wizard` 的 `master`。填好 PR 範本。

送出後維護者會審核。`master` 有分支保護:**必須通過 CI 檢查才能合併**,無法直接推送。

### 保持你的 fork 最新
```bash
git fetch upstream
git checkout master
git merge upstream/master
git push origin master
```

## 分支與 Commit 慣例

- 分支命名:`fix/...`、`feature/...`、`docs/...`、`test/...`、`build/...`。
- Commit 訊息:第一行簡短祈使句(≤72 字),必要時空一行後補充細節。一個 commit 做一件事。
- 一個 PR 聚焦一個主題;不要把不相關的變更混在一起。

## 開發環境與慣例(重要)

本專案是 Windows / IIS 上的 PowerShell + WPF 工具,有幾條**硬性慣例**,PR 不符合會被要求修正:

- **執行環境:Windows PowerShell 5.1**(非 PowerShell 7)。`WebAdministration` 只在 5.1 可用;WPF 需 `-STA`。
- **檔案編碼:**
  - 含中文的 `.ps1` / `.psm1` / `.xaml` / `.md` / `.iss` → **UTF-8 with BOM**(否則 PS 5.1 會用 Big5 誤讀而剖析失敗)。
  - `.cmd` / `.vbs` → **ASCII / 無 BOM**(BOM 會破壞批次/指令碼首行)。
- **Pester v5 作用域:** 測試裡的 `Import-Module`、dot-source、共用 setup **必須放在 `BeforeAll` 內**,不可放檔案頂層(頂層只在探索階段執行,會 `CommandNotFoundException`)。
- **不要**提交密鑰、憑證、`.pfx`、內網位址、帳密等敏感資訊。`engine\` 與 `installer\Output\` 不進版控。

## 測試

送 PR 前請先在本機跑過測試:

- **不需提權**的測試(純邏輯 / XAML 驗證 / 下載):
  ```powershell
  powershell.exe -NoProfile -ExecutionPolicy Bypass -File tests\Invoke-Pester51.ps1 -Path tests\<某測試>.Tests.ps1
  ```
- **需提權**的測試(建 IIS 站台 / 憑證 / 排程,需系統管理員 + IIS,會跳 UAC):
  ```powershell
  powershell.exe -NoProfile -ExecutionPolicy Bypass -File tests\Run-Tests-Elevated.ps1 -Path tests\<某測試>.Tests.ps1
  ```
- 新功能 / 修 bug 請附上對應的 Pester 測試。

## 建置安裝包

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tools\Get-WinAcme.ps1       # 下載並填入 engine\
powershell -NoProfile -ExecutionPolicy Bypass -File installer\Build-Installer.ps1 # 需要時自動用 winget 裝 Inno Setup
# 產出 installer\Output\AutoSSL-Setup.exe
```

## 審核與合併

- 每個 PR 會透過 `CODEOWNERS` 自動點名維護者審核。此審核屬**參考性質,不阻擋合併**。
- 合併的**硬性條件**(分支保護強制):
  - CI 狀態檢查 `Pester + PSScriptAnalyzer (Windows)` 通過。
  - 所有 PR 對話(review threads)皆已解決。
  - 分支已與 `master` 同步(落後時需先按 **Update branch**)。
- `master` 禁止直接推送,也禁止 force push 與刪除。

## 回報問題 / 安全性

- 一般 bug、建議:開 [Issue](https://github.com/akikuma2762/autossl-iis-wizard/issues)。
- **安全性弱點:** 本專案處理憑證與提權,請**不要公開張貼可利用的細節**。請改用 GitHub 的私密回報(repo → Security → Report a vulnerability),或私訊維護者,讓問題修好後再公開。

謝謝你的貢獻!
