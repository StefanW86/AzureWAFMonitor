function Format-WafHcl {
    <#
    .SYNOPSIS
        Renders a Terraform body in the layout terraform fmt produces.
    .DESCRIPTION
        Each node is a hashtable: @{ Comment = ... }, @{ Name = ...; Value = ... } for an
        attribute (string, int, bool or string array) or @{ Name = ...; Labels = @(...); Body = @(...) }
        for a block. Indents by two spaces and aligns the = of consecutive attributes.
        Strings are escaped, including ${ and %{ template sequences and control characters;
        control characters in comments become spaces.
    .PARAMETER Body
        The nodes of the body.
    .EXAMPLE
        Format-WafHcl -Body @(@{ Name = 'exclusion'; Body = @(@{ Name = 'selector'; Value = 'sessionId' }) })
    .NOTES
        Author: Stefan W
        Version: 1.0
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)][AllowEmptyCollection()][object[]]$Body
    )

    $ErrorActionPreference = 'Stop'
    $quote = {
        param([string]$Text)
        $escaped = $Text.Replace('\', '\\').Replace('"', '\"').Replace('${', '$${').Replace('%{', '%%{').
        Replace("`n", '\n').Replace("`r", '\r').Replace("`t", '\t')
        '"' + [regex]::Replace($escaped, '\p{Cc}', { param($m) '\u{0:x4}' -f [int][char]$m.Value }) + '"'
    }
    $render = {
        param($Value)
        if ($Value -is [bool]) { return $Value.ToString().ToLowerInvariant() }
        if ($Value -is [int]) { return [string]$Value }
        if ($Value -is [array]) { return '[' + (@($Value | ForEach-Object { & $quote $_ }) -join ', ') + ']' }
        & $quote $Value
    }
    $lines = [System.Collections.Generic.List[string]]::new()
    $attributes = [System.Collections.Generic.List[hashtable]]::new()
    $flush = {
        $width = ($attributes | ForEach-Object { $_.Name.Length } | Measure-Object -Maximum).Maximum
        foreach ($attribute in $attributes) {
            $lines.Add($attribute.Name.PadRight($width) + ' = ' + (& $render $attribute.Value))
        }
        $attributes.Clear()
    }

    foreach ($node in $Body) {
        if ($node.ContainsKey('Value')) {
            $attributes.Add($node)
            continue
        }
        & $flush
        if ($node.ContainsKey('Comment')) {
            $lines.Add('# ' + ($node.Comment -replace '\p{Cc}', ' '))
            continue
        }
        $labels = -join @($node.Labels | ForEach-Object { (& $quote $_) + ' ' })
        $lines.Add("$($node.Name) $labels{")
        foreach ($line in (Format-WafHcl -Body $node.Body) -split "`n") {
            $lines.Add("  $line")
        }
        $lines.Add('}')
    }
    & $flush
    $lines -join "`n"
}
