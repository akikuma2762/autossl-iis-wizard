Describe 'Smoke' {
    It 'Pester v5 可用' { (Get-Module Pester | Sort-Object Version -Descending | Select-Object -First 1).Version -ge [version]'5.0.0' | Should -BeTrue }
    It 'IIS 執行中' { (Get-Service W3SVC).Status | Should -Be 'Running' }
    It 'WebAdministration 於 PS5.1 可用' { Get-Module -ListAvailable -Name WebAdministration | Should -Not -BeNullOrEmpty }
}
