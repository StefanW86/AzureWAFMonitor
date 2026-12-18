function Invoke-WafQuery {
    <#
    .SYNOPSIS
        Runs one KQL query against Log Analytics.
    .DESCRIPTION
        Retries transient failures and turns access errors into German messages. Returns the rows
        and whether Log Analytics truncated the result (partial error other than a missing table, or the 500,000-row limit).
        A query on a workspace without any WAF table returns no rows.
    .PARAMETER WorkspaceId
        Log Analytics workspace ID.
    .PARAMETER Query
        Complete KQL text.
    .PARAMETER Top
        Row limit the query asks for; reaching exactly 500000 rows then does not count as truncated.
    .EXAMPLE
        Invoke-WafQuery -WorkspaceId $id -Query 'AzureDiagnostics | take 1'
    .NOTES
        Author: Stefan W
        Version: 1.0
    #>
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSReviewUnusedParameter', 'Query',
        Justification = 'Used inside a script block, which the rule does not see.')]
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param(
        [Parameter(Mandatory)][string]$WorkspaceId,
        [Parameter(Mandatory)][string]$Query,
        [int]$Top
    )

    $ErrorActionPreference = 'Stop'
    try {
        $response = Invoke-WithRetry -ScriptBlock {
            Invoke-AzOperationalInsightsQuery -WorkspaceId $WorkspaceId -Query $Query -Wait 600
        }
    } catch {
        $text = Get-WafErrorText -ErrorRecord $_
        if ($text -match 'Failed to resolve table') {
            return [pscustomobject]@{ Rows = @(); Truncated = $false }
        }
        if ($text -match '\b403\b|Forbidden|AuthorizationFailed') {
            throw ('Kein Zugriff auf Log-Analytics-Workspace ''{0}''. Benötigt wird die Rolle „Log Analytics Reader“ auf dem Workspace.' -f $WorkspaceId)
        }
        if ($text -match '\b404\b|NotFound') {
            throw "Log-Analytics-Workspace '$WorkspaceId' nicht gefunden. Bitte -WorkspaceId prüfen."
        }
        throw
    }

    $rows = @([System.Linq.Enumerable]::ToArray($response.Results))
    [pscustomobject]@{
        Rows      = $rows
        Truncated = ($null -ne $response.Error -and -not (Test-WafQueryErrorIgnorable -QueryError $response.Error)) -or ($rows.Count -eq 500000 -and $Top -ne 500000)
    }
}
