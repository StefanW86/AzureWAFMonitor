function New-WafDashboardHtml {
    <#
    .SYNOPSIS
        Writes the dashboard model as a self-contained HTML file.
    .DESCRIPTION
        Fills src/template/dashboard.html with the title, the inlined stylesheets, the import map
        (CDN modules pinned by SRI, app modules as data: URLs) and the model as JSON.
        Writes UTF-8 without BOM and returns the file.
    .PARAMETER Model
        The model from ConvertTo-WafDashboardModel.
    .PARAMETER OutputPath
        Target file; missing folders are created.
    .EXAMPLE
        New-WafDashboardHtml -Model $model -OutputPath ./out/demo.html
    .NOTES
        Author: Stefan W
        Version: 1.0
    #>
    [CmdletBinding(SupportsShouldProcess)]
    [OutputType([System.IO.FileInfo])]
    param(
        [Parameter(Mandatory)][System.Collections.IDictionary]$Model,
        [Parameter(Mandatory)][string]$OutputPath
    )

    $ErrorActionPreference = 'Stop'
    $template = Join-Path $PSScriptRoot '../template'
    $cdn = 'https://cdn.jsdelivr.net/npm'
    $modules = [ordered]@{
        'preact'       = @("$cdn/preact@11.3.0/dist/preact.mjs", 'sha384-BR1ayKCHSTGFbrRp7qRyBjsqZAsz6wppB9FMEHcmgGJT4Pz78RKhzyT7P4oSn7wZ')
        'preact/hooks' = @("$cdn/preact@11.3.0/hooks/dist/hooks.mjs", 'sha384-BnFSROj4rXCUk4MlT0VC++AxkVC0uU+uskg90zQyY76MDnHkYRBC8816TvP1Rgsl')
        'htm'          = @("$cdn/htm@3.1.1/dist/htm.mjs", 'sha384-k7/PyxcXOQ/zfJq1v0TM/CcBLQ2m2NzGg2tfHehdgJGqcY7RBwIP4Ye+ssG+QK1I')
    }
    $echarts = "<script src=`"$cdn/echarts@6.1.0/dist/echarts.min.js`" integrity=`"sha384-C2iskrW/uPW46KzOjrvJIQo4YkV8lkD+QS0CrDN18IIPIpT/g2USu8bTP3nvmIAD`" crossorigin=`"anonymous`"></script>"

    $imports = [ordered]@{}
    $integrity = [ordered]@{}
    foreach ($name in $modules.Keys) {
        $imports[$name] = $modules[$name][0]
        $integrity[$modules[$name][0]] = $modules[$name][1]
    }
    foreach ($file in Get-ChildItem -Path "$template/app/*.js" | Sort-Object -Property Name) {
        $imports["#app/$($file.Name)"] = 'data:text/javascript;base64,' + [Convert]::ToBase64String([IO.File]::ReadAllBytes($file.FullName))
    }
    $importMap = [ordered]@{ imports = $imports; integrity = $integrity } | ConvertTo-Json -Depth 3 -Compress

    $styles = (Get-ChildItem -Path "$template/styles/*.css" | Sort-Object -Property Name |
            ForEach-Object { [IO.File]::ReadAllText($_.FullName) }) -join "`n"
    # "<!--<script" or "</script" inside the data would derail the HTML parser; <, > and & only occur in JSON strings,
    # so the escapes are the same strings (and identical in 5.1, which escapes them itself).
    $data = ($Model | ConvertTo-Json -Depth 10 -Compress).Replace('<', '\u003c').Replace('>', '\u003e').Replace('&', '\u0026')

    # DATA last, so that placeholder text inside the data stays untouched.
    $html = [IO.File]::ReadAllText((Join-Path $template 'dashboard.html')).
    Replace('{{TITLE}}', "WAF Monitor – $([System.Net.WebUtility]::HtmlEncode($Model.meta.workspaceId))").
    Replace('{{STYLES}}', $styles).
    Replace('{{IMPORTMAP}}', "<script type=`"importmap`">$importMap</script>`n$echarts").
    Replace('{{DATA}}', $data)

    $path = $PSCmdlet.GetUnresolvedProviderPathFromPSPath($OutputPath)
    if ($PSCmdlet.ShouldProcess($path, 'Dashboard schreiben')) {
        $null = [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($path))
        [IO.File]::WriteAllText($path, $html, [Text.UTF8Encoding]::new($false))
        [System.IO.FileInfo]::new($path)
    }
}
