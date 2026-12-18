function Resolve-WafTimeRange {
    <#
    .SYNOPSIS
        Resolves -Last or -From/-To into a UTC time range.
    .DESCRIPTION
        Without any argument the last 24 hours apply. -From/-To without offset are local time.
        Returns an object with From and To as UTC DateTime values.
    .PARAMETER Last
        Relative range such as 24h or 7d, from 1h to 90d.
    .PARAMETER From
        Start of the range; requires -To.
    .PARAMETER To
        End of the range; requires -From and must not lie in the future.
    .EXAMPLE
        Resolve-WafTimeRange -Last 7d
    .NOTES
        Author: Stefan W
        Version: 1.0
    #>
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param(
        [string]$Last,
        [datetime]$From,
        [datetime]$To
    )

    $ErrorActionPreference = 'Stop'
    $hasFrom = $PSBoundParameters.ContainsKey('From')
    $hasTo = $PSBoundParameters.ContainsKey('To')
    $now = (Get-Date).ToUniversalTime()

    if ($PSBoundParameters.ContainsKey('Last') -and ($hasFrom -or $hasTo)) {
        throw '-Last und -From/-To sind nicht kombinierbar.'
    }
    if ($hasFrom -ne $hasTo) {
        throw '-From und -To sind nur zusammen gültig.'
    }

    if ($hasFrom) {
        $fromUtc = $From.ToUniversalTime()
        $toUtc = $To.ToUniversalTime()
        if ($fromUtc -ge $toUtc) {
            throw '-From muss vor -To liegen.'
        }
        if ($toUtc -gt $now) {
            throw '-To liegt in der Zukunft.'
        }
        return [pscustomobject]@{ From = $fromUtc; To = $toUtc }
    }

    if (-not $Last) {
        $Last = '24h'
    }
    $hours = 0
    if ($Last -match '^(\d{1,4})([hd])$') {
        $hours = [int]$Matches[1] * $(if ($Matches[2] -eq 'd') { 24 } else { 1 })
    }
    if ($hours -lt 1 -or $hours -gt 90 * 24) {
        throw "Ungültiger Wert für -Last: '$Last'. Erlaubt sind 1h bis 90d, z. B. 24h oder 7d."
    }
    [pscustomobject]@{ From = $now.AddHours(-$hours); To = $now }
}
