function Protect-WafValue {
    <#
    .SYNOPSIS
        Shortens a matched value and masks it for sensitive fields.
    .DESCRIPTION
        Values longer than 40 characters are cut to 40 characters plus an ellipsis. If the
        match variable or selector looks like a credential, the value becomes ***.
        -Full returns the value unchanged.
    .PARAMETER Value
        The matched value.
    .PARAMETER MatchVar
        The match variable, e.g. REQUEST_HEADERS.
    .PARAMETER Selector
        The selector, e.g. Authorization.
    .PARAMETER Full
        Returns the value unchanged.
    .EXAMPLE
        Protect-WafValue -Value $event.MatchValue -MatchVar $event.MatchVar -Selector $event.Selector
    .NOTES
        Author: Stefan W
        Version: 1.0
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [AllowEmptyString()][AllowNull()][string]$Value,
        [AllowEmptyString()][AllowNull()][string]$MatchVar,
        [AllowEmptyString()][AllowNull()][string]$Selector,
        [switch]$Full
    )

    if ($Full) {
        return $Value
    }
    if ("$MatchVar $Selector" -match 'password|passwd|pwd|token|secret|authorization|apikey|api-key') {
        return '***'
    }
    if ($Value.Length -gt 40) {
        return $Value.Substring(0, 40) + [char]0x2026
    }
    $Value
}
