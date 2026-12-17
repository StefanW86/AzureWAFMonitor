function Test-WafQueryErrorIgnorable {
    <#
    .SYNOPSIS
        Tells whether a query response error only reports tables or columns that do not exist.
    .DESCRIPTION
        A workspace usually has only one of the two WAF tables, so union isfuzzy returns the rows
        together with a "Failed to resolve" error. Such an error is no truncation. Every leaf message
        (Details and InnerError, recursively) must be of that kind; any other message, e.g. a result
        or memory limit, makes the error relevant.
    .PARAMETER QueryError
        The Error property of the response; an object with Message, Details and InnerError, or a string.
    .EXAMPLE
        Test-WafQueryErrorIgnorable -QueryError $response.Error
    .NOTES
        Author: Stefan W
        Version: 1.0
    #>
    [CmdletBinding()]
    [OutputType([bool])]
    param(
        [Parameter(Mandatory)][AllowNull()][object]$QueryError
    )

    if ($null -eq $QueryError) {
        return $false
    }
    if ($QueryError -is [string]) {
        return $QueryError -match 'Failed to resolve (table|.*expression)'
    }
    $children = @(foreach ($name in 'Details', 'InnerError') {
            $property = $QueryError.PSObject.Properties[$name]
            if ($property) {
                $property.Value
            }
        }) | Where-Object { $null -ne $_ }
    if (-not $children) {
        return [bool]($QueryError.PSObject.Properties['Message'] -and (Test-WafQueryErrorIgnorable -QueryError ([string]$QueryError.Message)))
    }
    foreach ($child in $children) {
        if (-not (Test-WafQueryErrorIgnorable -QueryError $child)) {
            return $false
        }
    }
    $true
}
