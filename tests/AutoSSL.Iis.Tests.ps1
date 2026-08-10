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
