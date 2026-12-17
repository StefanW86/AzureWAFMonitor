BeforeAll {
    . "$PSScriptRoot/../../src/ps/Protect-WafValue.ps1"
    $script:fifty = 'abcdefghij' * 5
}

Describe 'Protect-WafValue' {
    It 'shortens 50 characters to 40 plus ellipsis' {
        Protect-WafValue -Value $fifty -MatchVar 'REQUEST_COOKIES' -Selector 'sessionId' |
            Should -BeExactly ('abcdefghij' * 4 + [char]0x2026)
    }

    It 'masks selector <Selector>' -TestCases @(
        @{ Selector = 'X-Api-Key' }, @{ Selector = 'userToken' }, @{ Selector = 'PASSWD' }, @{ Selector = 'Authorization' }
    ) {
        Protect-WafValue -Value 'abc' -MatchVar 'REQUEST_HEADERS' -Selector $Selector | Should -BeExactly '***'
    }

    It 'masks when the match variable is sensitive' {
        Protect-WafValue -Value 'abc' -MatchVar 'ARGS_POST:client_secret' -Selector '' | Should -BeExactly '***'
    }

    It 'keeps the full value with -Full' {
        Protect-WafValue -Value $fifty -MatchVar 'REQUEST_HEADERS' -Selector 'userToken' -Full | Should -BeExactly $fifty
    }

    It 'keeps short values unchanged' {
        Protect-WafValue -Value "' or 1=1--" -MatchVar 'ARGS' -Selector 'q' | Should -BeExactly "' or 1=1--"
    }

    It 'keeps an empty value' {
        Protect-WafValue -Value '' -MatchVar 'REQUEST_URI' -Selector '' | Should -BeExactly ''
    }
}
