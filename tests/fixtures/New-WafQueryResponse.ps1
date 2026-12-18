function New-WafQueryResponse {
    <#
    .SYNOPSIS
        Builds a fake Invoke-AzOperationalInsightsQuery response for tests.
    .DESCRIPTION
        Rows come from tests/fixtures/query-<Fixture>.json (all values as strings, like Log Analytics)
        or from -Rows. Results is typed as psobject[] like the real IEnumerable[psobject].
    .PARAMETER Fixture
        Fixture name, e.g. facts for query-facts.json.
    .PARAMETER Rows
        Explicit rows instead of a fixture.
    .PARAMETER QueryError
        Value of the response's Error property, e.g. a PartialError.
    .EXAMPLE
        New-WafQueryResponse -Fixture facts
    .NOTES
        Author: Stefan W
        Version: 1.0
    #>
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Creates objects in memory only.')]
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param(
        [string]$Fixture,
        [object[]]$Rows = @(),
        [object]$QueryError
    )

    if ($Fixture) {
        $Rows = Get-Content -Raw -Path "$PSScriptRoot/query-$Fixture.json" | ConvertFrom-Json
    }
    [pscustomobject]@{ Results = [psobject[]]@($Rows); Error = $QueryError }
}
