Describe 'Get-WinAcme' {
    It '下載並取得可執行的 wacs.exe' {
        $dest = Join-Path $env:TEMP 'autossl-engine-test'
        $wacs = & "$PSScriptRoot\..\tools\Get-WinAcme.ps1" -Destination $dest
        Test-Path $wacs | Should -BeTrue
        (& $wacs --version) 2>&1 | Out-String | Should -Match 'win-acme'
        Remove-Item $dest -Recurse -Force -ErrorAction SilentlyContinue
    }
}