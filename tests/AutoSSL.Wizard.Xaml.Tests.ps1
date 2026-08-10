Describe 'Wizard XAML' {
    It '所有具名元件可解析(-ValidateXaml 回傳 0)' {
        $ps = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
        & $ps -NoProfile -ExecutionPolicy Bypass -STA -File "$PSScriptRoot\..\src\AutoSSL.Wizard.ps1" -ValidateXaml
        $LASTEXITCODE | Should -Be 0
    }
}
