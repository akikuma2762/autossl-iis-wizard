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
