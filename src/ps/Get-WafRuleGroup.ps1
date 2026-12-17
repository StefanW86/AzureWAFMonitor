function Get-WafRuleGroup {
    <#
    .SYNOPSIS
        Returns the rule group name of a managed rule.
    .DESCRIPTION
        Uses the group from the log row if present, otherwise looks the rule ID prefix up in
        src/data/RuleGroups.psd1 for the rule set type. Returns nothing for an unknown group.
    .PARAMETER RuleSetType
        Managed rule set type, e.g. OWASP or Microsoft_DefaultRuleSet.
    .PARAMETER RuleId
        Rule ID, e.g. 942100.
    .PARAMETER RuleGroup
        Rule group from the log row, may be empty.
    .EXAMPLE
        Get-WafRuleGroup -RuleSetType 'OWASP' -RuleId '920230'
    .NOTES
        Author: Stefan W
        Version: 1.0
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)][AllowEmptyString()][string]$RuleSetType,
        [Parameter(Mandatory)][string]$RuleId,
        [AllowEmptyString()][AllowNull()][string]$RuleGroup
    )

    if ($RuleGroup) {
        return $RuleGroup
    }
    $groups = (Import-PowerShellDataFile -Path "$PSScriptRoot/../data/RuleGroups.psd1")[$RuleSetType]
    if ($groups) {
        $prefix = $groups.Keys | Where-Object { $RuleId.StartsWith($_) } | Select-Object -First 1
        if ($prefix) {
            $groups[$prefix]
        }
    }
}
