function Get-WafErrorText {
    <#
    .SYNOPSIS
        Collects the searchable text of an error including all inner exceptions.
    .DESCRIPTION
        Az cmdlets wrap HTTP failures differently in PowerShell 5.1 and 7, so status codes are searched
        in the type names, messages and HTTP responses of the whole exception chain.
    .PARAMETER ErrorRecord
        The caught error.
    .EXAMPLE
        try { Invoke-AzOperationalInsightsQuery @query } catch { Get-WafErrorText -ErrorRecord $_ }
    .NOTES
        Author: Stefan W
        Version: 1.0
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)][System.Management.Automation.ErrorRecord]$ErrorRecord
    )

    $parts = for ($ex = $ErrorRecord.Exception; $ex; $ex = $ex.InnerException) {
        $ex.GetType().Name
        $ex.Message
        if ($ex.PSObject.Properties['Response'] -and $ex.Response) {
            [string]$ex.Response.StatusCode
            [string]$ex.Response.Content
        }
    }
    $parts -join "`n"
}
