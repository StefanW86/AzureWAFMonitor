BeforeAll {
    . "$PSScriptRoot/../../src/ps/Get-WafRuleGroup.ps1"
}

Describe 'Get-WafRuleGroup' {
    It 'prefers the group from the row' {
        Get-WafRuleGroup -RuleSetType 'OWASP' -RuleId '942100' -RuleGroup 'CUSTOM' | Should -Be 'CUSTOM'
    }

    It 'resolves <RuleId> in <RuleSetType> by prefix' -ForEach @(
        @{ RuleSetType = 'Microsoft_DefaultRuleSet'; RuleId = '942100'; Expected = 'SQLI' }
        @{ RuleSetType = 'Microsoft_DefaultRuleSet'; RuleId = '99005002'; Expected = 'MS-ThreatIntel-WebShells' }
        @{ RuleSetType = 'OWASP'; RuleId = '920230'; Expected = 'REQUEST-920-PROTOCOL-ENFORCEMENT' }
        @{ RuleSetType = 'OWASP'; RuleId = '913100'; Expected = 'REQUEST-913-SCANNER-DETECTION' }
    ) {
        Get-WafRuleGroup -RuleSetType $RuleSetType -RuleId $RuleId | Should -Be $Expected
    }

    It 'returns nothing for an unknown rule' {
        Get-WafRuleGroup -RuleSetType 'OWASP' -RuleId '999999' -RuleGroup '' | Should -BeNullOrEmpty
        Get-WafRuleGroup -RuleSetType 'Microsoft_BotManagerRuleSet' -RuleId '100100' | Should -BeNullOrEmpty
    }
}
