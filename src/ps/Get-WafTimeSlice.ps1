function Get-WafTimeSlice {
    <#
    .SYNOPSIS
        Splits a time range into consecutive slices of at most one day.
    .DESCRIPTION
        Slices are ascending, without gaps or overlap; each ends where the next begins.
    .PARAMETER From
        Start of the range.
    .PARAMETER To
        End of the range.
    .EXAMPLE
        Get-WafTimeSlice -From $range.From -To $range.To
    .NOTES
        Author: Stefan W
        Version: 1.0
    #>
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param(
        [Parameter(Mandatory)][datetime]$From,
        [Parameter(Mandatory)][datetime]$To
    )

    for ($start = $From; $start -lt $To; $start = $end) {
        $end = $start.AddDays(1)
        if ($end -gt $To) {
            $end = $To
        }
        [pscustomobject]@{ From = $start; To = $end }
    }
}
