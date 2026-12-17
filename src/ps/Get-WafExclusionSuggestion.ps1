function Get-WafExclusionSuggestion {
    <#
    .SYNOPSIS
        Suggests a Terraform exclusion for a candidate, or alternatives if none is possible.
    .DESCRIPTION
        Returns kind exclusion with the exclusion block, or kind alternatives with the reason
        and, narrowest first, a per-URI policy, a rule override and an allowing custom rule.
    .PARAMETER Candidate
        Candidate row with Policy, RuleSetType, RuleSetVersion, RuleId, MatchVar, SelectorKey,
        Uris and SampleUris.
    .PARAMETER RuleGroup
        Resolved rule group name; empty if unknown.
    .EXAMPLE
        Get-WafExclusionSuggestion -Candidate $row -RuleGroup 'SQLI'
    .NOTES
        Author: Stefan W
        Version: 1.0
    #>
    [CmdletBinding()]
    [OutputType([System.Collections.Specialized.OrderedDictionary])]
    param(
        [Parameter(Mandatory)][psobject]$Candidate,
        [AllowEmptyString()][AllowNull()][string]$RuleGroup
    )

    $ErrorActionPreference = 'Stop'
    $variables = @{
        ARGS = 'RequestArgValues'; ARGS_GET = 'RequestArgValues'; ARGS_POST = 'RequestArgValues'
        ARGS_NAMES = 'RequestArgKeys'; ARGS_GET_NAMES = 'RequestArgKeys'; ARGS_POST_NAMES = 'RequestArgKeys'
        REQUEST_COOKIES = 'RequestCookieValues'; REQUEST_COOKIES_NAMES = 'RequestCookieKeys'
        REQUEST_HEADERS = 'RequestHeaderValues'; REQUEST_HEADERS_NAMES = 'RequestHeaderKeys'
    }
    $attribute = { param($Name, $Value) @{ Name = $Name; Value = $Value } }
    $block = { param($Name, [object[]]$Body, [string[]]$Labels = @()) @{ Name = $Name; Labels = $Labels; Body = $Body } }
    $comment = { param($Text) @{ Comment = $Text } }
    $alternative = { param($Title, $Description, [object[]]$Body) [ordered]@{ title = $Title; description = $Description; hcl = Format-WafHcl -Body $Body } }

    $ruleId = [string]$Candidate.RuleId
    $ruleSetType = & $attribute 'type' ([string]$Candidate.RuleSetType)
    $ruleSetVersion = & $attribute 'version' ([string]$Candidate.RuleSetVersion)
    $groupName = & $attribute 'rule_group_name' $RuleGroup
    $paths = [string[]]@($Candidate.SampleUris)
    $variable = $variables[[string]$Candidate.MatchVar]
    $key = [string]$Candidate.SelectorKey
    $selector = $key
    $operator = 'Equals'
    if ($key.EndsWith('*')) {
        $selector = $key.TrimEnd('*')
        $operator = 'StartsWith'
    }

    $reason = if (-not $RuleGroup) {
        'Regelgruppe unbekannt'
    } elseif (-not $variable) {
        "Die Regel matcht auf $($Candidate.MatchVar). Exclusions gelten nur für Header, Cookies und Argumente mit Namen."
    } elseif (-not $key) {
        'Die Regel matcht ohne Selector. Exclusions brauchen den Namen des Headers, Cookies oder Arguments.'
    } elseif ($operator -eq 'StartsWith' -and $selector.Length -lt 3) {
        'Der Selector variiert ohne gemeinsames Präfix von mindestens 3 Zeichen.'
    }

    if (-not $reason) {
        $scoped = $Candidate.RuleSetType -ne 'OWASP' -or [version]$Candidate.RuleSetVersion -ge [version]'3.2'
        $exclusion = @(
            & $attribute 'match_variable' $(if ($scoped) { $variable } else { $variable -replace '(Values|Keys)$', 'Names' })
            & $attribute 'selector' $selector
            & $attribute 'selector_match_operator' $operator
            if ($scoped) {
                & $block 'excluded_rule_set' @(
                    $ruleSetType
                    $ruleSetVersion
                    & $block 'rule_group' @($groupName; & $attribute 'excluded_rules' ([string[]]@($ruleId)))
                )
            }
        )
        return [ordered]@{
            kind         = 'exclusion'
            reason       = if ($scoped) { '' } else { 'Regelsatz < 3.2: Exclusion gilt für alle Regeln der Policy. Upgrade auf 3.2 erlaubt eine Eingrenzung auf die Regel.' }
            hcl          = Format-WafHcl -Body @(
                & $comment "$($Candidate.Policy): $ruleId $RuleGroup · $($Candidate.MatchVar):$key"
                & $block 'exclusion' $exclusion
            )
            alternatives = @()
        }
    }

    $ruleSet = & $block 'managed_rule_set' @(
        $ruleSetType
        $ruleSetVersion
        & $block 'rule_group_override' @(
            $groupName
            & $block 'rule' @(& $attribute 'id' $ruleId; & $attribute 'enabled' $false)
        )
    )
    $pathList = $paths -join ', '
    [ordered]@{
        kind         = 'alternatives'
        reason       = $reason
        hcl          = ''
        alternatives = @(
            if ($RuleGroup -and $Candidate.Uris -le 3) {
                & $alternative "Per-URI-Policy für $pathList ohne Regel $ruleId" `
                    'Eigene Policy nur für diese Pfade ohne die Regel; alle anderen Regeln bleiben aktiv.' @(
                    & $block 'resource' -Labels 'azurerm_web_application_firewall_policy', "$($Candidate.Policy)_$($ruleId)_uri" -Body @(
                        & $comment "policy_settings wie $($Candidate.Policy) übernehmen"
                        & $comment "Dem Path-Rule $pathList des Gateways zuweisen"
                        & $block 'managed_rules' @($ruleSet)
                    )
                )
            }
            if ($RuleGroup) {
                & $alternative "Regel $ruleId in der ganzen Policy deaktivieren" `
                    'Schaltet die Regel für alle Anfragen der Policy ab.' @($ruleSet)
            }
            & $alternative 'Custom Rule mit Allow für den Pfad' `
                'Lässt Anfragen auf den Pfad ohne weitere Prüfung durch; umgeht alle Managed Rules.' @(
                & $block 'custom_rules' @(
                    & $comment 'Priorität an bestehende Custom Rules anpassen'
                    & $attribute 'name' "AllowFp$ruleId"
                    & $attribute 'priority' 100
                    & $attribute 'rule_type' 'MatchRule'
                    & $attribute 'action' 'Allow'
                    & $block 'match_conditions' @(
                        & $block 'match_variables' @(& $attribute 'variable_name' 'RequestUri')
                        & $attribute 'operator' 'BeginsWith'
                        & $attribute 'match_values' $paths
                    )
                )
            )
        )
    }
}
