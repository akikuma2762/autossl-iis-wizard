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
