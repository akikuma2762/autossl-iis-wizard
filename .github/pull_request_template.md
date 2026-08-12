## 變更說明 / What & why
<!-- 這個 PR 做了什麼、為什麼需要它 -->


## 關聯 Issue / Related issue
<!-- 例:Closes #123 / Refs #45;沒有可留白 -->


## 變更類型 / Type of change
- [ ] Bug 修正 (bug fix)
- [ ] 新功能 (feature)
- [ ] 文件 (docs)
- [ ] 重構 / 清理 (refactor)
- [ ] 測試 (test)
- [ ] 建置 / 封裝 (build / installer)

## 測試方式 / How tested
<!-- 你怎麼驗證的?跑了哪些測試?貼上結果更好 -->
- [ ] 非提權測試:`powershell.exe -File tests\Invoke-Pester51.ps1 -Path <測試檔>`(Windows PowerShell 5.1)
- [ ] 提權測試:`tests\Run-Tests-Elevated.ps1 -Path <測試檔>`(需 IIS + 系統管理員 / UAC)
- [ ] 手動驗證(請說明):

## 檢查清單 / Checklist
- [ ] 已在 **Windows PowerShell 5.1** 下跑過相關 Pester 測試且通過
- [ ] 含中文的 `.ps1` / `.psm1` / `.xaml` / `.md` / `.iss` 存為 **UTF-8 with BOM**;`.cmd` / `.vbs` 為 **ASCII 無 BOM**
- [ ] 新增/修改的 Pester 測試,其 `Import-Module` 與 dot-source 放在 `BeforeAll` 內(Pester v5 作用域)
- [ ] 有需要時已更新文件(`README.md` / `docs\使用手冊.md` / `docs\部署指南.md`)
- [ ] 沒有把密鑰、憑證、內網位址、帳密等敏感資訊寫進程式碼或提交訊息
- [ ] 已閱讀並遵循 [`CONTRIBUTING.md`](../CONTRIBUTING.md)
