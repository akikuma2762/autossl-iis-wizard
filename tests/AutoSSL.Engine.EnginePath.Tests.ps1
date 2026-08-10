Describe 'Get-AutoSSLEnginePath' {
    BeforeAll {
        Import-Module "$PSScriptRoot\..\src\AutoSSL.Engine.psm1" -Force
        $script:tmp = Join-Path $env:TEMP ('autossl-eng-' + [guid]::NewGuid().ToString('N'))
        # installed layout: <base>\engine\wacs.exe
        $script:inst = Join-Path $tmp 'app'
        New-Item -ItemType Directory -Path (Join-Path $inst 'engine') -Force | Out-Null
        Set-Content -Path (Join-Path $inst 'engine\wacs.exe') -Value 'x'
        # dev layout: <base>\..\engine\wacs.exe  (base = <root>\src)
        $script:root = Join-Path $tmp 'devroot'
        New-Item -ItemType Directory -Path (Join-Path $root 'src') -Force | Out-Null
        New-Item -ItemType Directory -Path (Join-Path $root 'engine') -Force | Out-Null
        Set-Content -Path (Join-Path $root 'engine\wacs.exe') -Value 'x'
    }
    AfterAll { Remove-Item $script:tmp -Recurse -Force -ErrorAction SilentlyContinue }
    It '安裝佈局:回傳 {app}\engine\wacs.exe' {
        Get-AutoSSLEnginePath -BasePath $inst | Should -Be (Join-Path $inst 'engine\wacs.exe')
    }
    It '開發樹佈局:回傳 ..\engine\wacs.exe' {
        (Get-AutoSSLEnginePath -BasePath (Join-Path $root 'src')) -replace '\\','/' |
            Should -Match 'devroot/(engine|src/\.\./engine)/wacs\.exe'
    }
    It '都不存在時回傳安裝佈局路徑(供合理錯誤訊息)' {
        Get-AutoSSLEnginePath -BasePath (Join-Path $tmp 'nope') | Should -Be (Join-Path (Join-Path $tmp 'nope') 'engine\wacs.exe')
    }
}
