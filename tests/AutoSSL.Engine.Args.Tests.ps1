Import-Module "$PSScriptRoot\..\src\AutoSSL.Engine.psm1" -Force
Describe 'Build-WacsArguments' {
    It '組出正確的非互動參數' {
        $a = Build-WacsArguments -SiteId 3 -Hosts @('a.com','b.com') -Email 'me@x.com' -AcceptTos
        $s = $a -join ' '
        $s | Should -Be '--source iis --siteid 3 --host a.com,b.com --emailaddress me@x.com --installation iis --store certificatestore --notaskscheduler --accepttos'
    }
    It '用 --source 而非已淘汰的 --target' {
        $s = (Build-WacsArguments -SiteId 1 -Hosts 'a.com' -Email 'e@x.com') -join ' '
        $s | Should -Match '(^|\s)--source\s'
        $s | Should -Not -Match '(^|\s)--target(\s|$)'
    }
    It '加上 --notaskscheduler,避免 win-acme 另建重複的續期排程' {
        (Build-WacsArguments -SiteId 1 -Hosts 'a.com' -Email 'e@x.com') -join ' ' |
            Should -Match '--notaskscheduler'
    }
    It '未同意 ToS 時不含 --accepttos' {
        (Build-WacsArguments -SiteId 1 -Hosts 'a.com' -Email 'e@x.com') -join ' ' |
            Should -Not -Match '--accepttos'
    }
    It '缺網域丟例外' {
        { Build-WacsArguments -SiteId 1 -Hosts @() -Email 'e@x.com' } | Should -Throw
    }
}