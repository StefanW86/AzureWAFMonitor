BeforeDiscovery {
    $script:hasTerraform = [bool](Get-Command -Name terraform -ErrorAction SilentlyContinue)
}

BeforeAll {
    . "$PSScriptRoot/../../src/ps/Format-WafHcl.ps1"
    . "$PSScriptRoot/../../src/ps/Get-WafExclusionSuggestion.ps1"

    $script:row = {
        param([hashtable]$Values)
        $base = [ordered]@{
            Policy = 'waf-shop-prod'; RuleSetType = 'Microsoft_DefaultRuleSet'; RuleSetVersion = '2.1'; RuleId = '942100'
            MatchVar = 'REQUEST_COOKIES'; SelectorKey = 'sessionId'; Selectors = 1; Uris = 4
            SampleUris = [string[]]@('/checkout', '/cart', '/account/orders', '/product/4711')
        }
        foreach ($key in $Values.Keys) { $base[$key] = $Values[$key] }
        [pscustomobject]$base
    }
    $script:suggest = {
        param([hashtable]$Values, [string]$Group = 'SQLI')
        Get-WafExclusionSuggestion -Candidate (& $row $Values) -RuleGroup $Group
    }
    $script:uriRow = @{
        Policy = 'waf-pol-api'; RuleSetType = 'OWASP'; RuleSetVersion = '3.2'; RuleId = '931130'
        MatchVar = 'REQUEST_URI'; SelectorKey = ''; Uris = 1; SampleUris = [string[]]@('/api/v1/import')
    }
    $script:uriGroup = 'REQUEST-931-APPLICATION-ATTACK-RFI'
}

Describe 'Get-WafExclusionSuggestion' {
    It 'suggests an exclusion for a cookie value' {
        $result = & $suggest @{}

        $result.kind | Should -Be 'exclusion'
        $result.alternatives | Should -HaveCount 0
        $result.hcl | Should -BeExactly (@(
                '# waf-shop-prod: 942100 SQLI · REQUEST_COOKIES:sessionId'
                'exclusion {'
                '  match_variable          = "RequestCookieValues"'
                '  selector                = "sessionId"'
                '  selector_match_operator = "Equals"'
                '  excluded_rule_set {'
                '    type    = "Microsoft_DefaultRuleSet"'
                '    version = "2.1"'
                '    rule_group {'
                '      rule_group_name = "SQLI"'
                '      excluded_rules  = ["942100"]'
                '    }'
                '  }'
                '}'
            ) -join "`n")
    }

    It 'maps <MatchVar> to <Expected>' -ForEach @(
        @{ MatchVar = 'ARGS'; Expected = 'RequestArgValues' }
        @{ MatchVar = 'ARGS_POST_NAMES'; Expected = 'RequestArgKeys' }
        @{ MatchVar = 'REQUEST_COOKIES_NAMES'; Expected = 'RequestCookieKeys' }
        @{ MatchVar = 'REQUEST_HEADERS'; Expected = 'RequestHeaderValues' }
        @{ MatchVar = 'REQUEST_HEADERS_NAMES'; Expected = 'RequestHeaderKeys' }
    ) {
        $result = & $suggest @{ MatchVar = $MatchVar; SelectorKey = 'X-Foo' }

        $result.kind | Should -Be 'exclusion'
        $result.hcl | Should -Match "match_variable\s+= `"$Expected`""
    }

    It 'excludes for the whole policy below OWASP 3.2' {
        $result = & $suggest @{ RuleSetType = 'OWASP'; RuleSetVersion = '3.1' } 'REQUEST-942-APPLICATION-ATTACK-SQLI'

        $result.kind | Should -Be 'exclusion'
        $result.reason | Should -BeLike '*gilt für alle Regeln*'
        $result.hcl | Should -BeExactly (@(
                '# waf-shop-prod: 942100 REQUEST-942-APPLICATION-ATTACK-SQLI · REQUEST_COOKIES:sessionId'
                'exclusion {'
                '  match_variable          = "RequestCookieNames"'
                '  selector                = "sessionId"'
                '  selector_match_operator = "Equals"'
                '}'
            ) -join "`n")
    }

    It 'uses StartsWith for a varying selector with a prefix' {
        $result = & $suggest @{ RuleId = '942430'; SelectorKey = 'sess_*'; Selectors = 27 }

        $result.kind | Should -Be 'exclusion'
        $result.hcl | Should -Match '(?m)^  selector                = "sess_"$'
        $result.hcl | Should -Match '(?m)^  selector_match_operator = "StartsWith"$'
    }

    It 'offers alternatives for a varying selector with a short prefix' {
        $result = & $suggest @{ SelectorKey = 'ab*'; Selectors = 5 }

        $result.kind | Should -Be 'alternatives'
        $result.hcl | Should -BeExactly ''
        $result.reason | Should -BeLike '*Präfix*'
    }

    It 'offers alternatives for an empty selector' {
        $result = & $suggest @{ MatchVar = 'ARGS'; SelectorKey = '' }

        $result.kind | Should -Be 'alternatives'
        $result.reason | Should -BeLike '*Selector*'
    }

    It 'offers the narrowest alternative first for REQUEST_URI' {
        $result = & $suggest $uriRow $uriGroup

        $result.kind | Should -Be 'alternatives'
        $result.hcl | Should -BeExactly ''
        $result.reason | Should -Be 'Die Regel matcht auf REQUEST_URI. Exclusions gelten nur für Header, Cookies und Argumente mit Namen.'
        @($result.alternatives.title) | Should -Be @(
            'Per-URI-Policy für /api/v1/import ohne Regel 931130'
            'Regel 931130 in der ganzen Policy deaktivieren'
            'Custom Rule mit Allow für den Pfad'
        )
        $result.alternatives[2].description | Should -BeLike '*umgeht alle Managed Rules*'
        $result.alternatives[0].hcl | Should -BeExactly (@(
                'resource "azurerm_web_application_firewall_policy" "waf-pol-api_931130_uri" {'
                '  # policy_settings wie waf-pol-api übernehmen'
                '  # Dem Path-Rule /api/v1/import des Gateways zuweisen'
                '  managed_rules {'
                '    managed_rule_set {'
                '      type    = "OWASP"'
                '      version = "3.2"'
                '      rule_group_override {'
                '        rule_group_name = "REQUEST-931-APPLICATION-ATTACK-RFI"'
                '        rule {'
                '          id      = "931130"'
                '          enabled = false'
                '        }'
                '      }'
                '    }'
                '  }'
                '}'
            ) -join "`n")
        $result.alternatives[1].hcl | Should -BeExactly (@(
                'managed_rule_set {'
                '  type    = "OWASP"'
                '  version = "3.2"'
                '  rule_group_override {'
                '    rule_group_name = "REQUEST-931-APPLICATION-ATTACK-RFI"'
                '    rule {'
                '      id      = "931130"'
                '      enabled = false'
                '    }'
                '  }'
                '}'
            ) -join "`n")
        $result.alternatives[2].hcl | Should -BeExactly (@(
                'custom_rules {'
                '  # Priorität an bestehende Custom Rules anpassen'
                '  name      = "AllowFp931130"'
                '  priority  = 100'
                '  rule_type = "MatchRule"'
                '  action    = "Allow"'
                '  match_conditions {'
                '    match_variables {'
                '      variable_name = "RequestUri"'
                '    }'
                '    operator     = "BeginsWith"'
                '    match_values = ["/api/v1/import"]'
                '  }'
                '}'
            ) -join "`n")
    }

    It 'drops the per-URI policy for more than three URIs' {
        $values = $uriRow.Clone()
        $values.Uris = 5

        $result = & $suggest $values $uriGroup

        @($result.alternatives.title) | Should -Be @(
            'Regel 931130 in der ganzen Policy deaktivieren'
            'Custom Rule mit Allow für den Pfad'
        )
    }

    It 'offers only the custom rule for an unknown rule group' {
        $result = & $suggest @{ RuleSetType = 'OWASP'; RuleSetVersion = '3.2'; RuleId = '999999'; Uris = 1 } ''

        $result.kind | Should -Be 'alternatives'
        $result.reason | Should -Be 'Regelgruppe unbekannt'
        @($result.alternatives.title) | Should -Be @('Custom Rule mit Allow für den Pfad')
    }

    It 'escapes quotes, backslashes and interpolation in strings' {
        $result = & $suggest @{ MatchVar = 'ARGS'; SelectorKey = 'a"b\c${d}' }

        $result.hcl | Should -Match ([regex]::Escape('selector                = "a\"b\\c$${d}"'))
    }

    It 'produces HCL that terraform fmt leaves unchanged' -Skip:(-not $hasTerraform) {
        $results = @(
            & $suggest @{}
            & $suggest @{ RuleSetType = 'OWASP'; RuleSetVersion = '3.1' } 'X'
            & $suggest @{ RuleId = '942430'; SelectorKey = 'sess_*'; Selectors = 27 }
            & $suggest @{ MatchVar = 'ARGS'; SelectorKey = 'a"b\c${d}' }
            & $suggest $uriRow $uriGroup
            & $suggest @{ MatchVar = 'REQUEST_URI'; SelectorKey = ''; Uris = 3; SampleUris = [string[]]@('/a', '/b', '/c') }
        )
        $hcl = @($results | ForEach-Object { $_.hcl; $_.alternatives.hcl } | Where-Object { $_ })
        $dir = Join-Path -Path $TestDrive -ChildPath 'hcl'
        $null = New-Item -ItemType Directory -Path $dir
        $encoding = [System.Text.UTF8Encoding]::new($false)
        for ($i = 0; $i -lt $hcl.Count; $i++) {
            [System.IO.File]::WriteAllText((Join-Path -Path $dir -ChildPath "s$i.tf"), $hcl[$i] + "`n", $encoding)
        }

        $output = & terraform fmt -check -list=true $dir

        $LASTEXITCODE | Should -Be 0 -Because "unformatted: $output"
        $hcl.Count | Should -Be 12
    }
}
