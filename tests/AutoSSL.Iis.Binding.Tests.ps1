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
