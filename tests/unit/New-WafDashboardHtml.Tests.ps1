BeforeAll {
    . "$PSScriptRoot/../../src/ps/New-WafDashboardHtml.ps1"

    $model = [ordered]@{
        meta       = [ordered]@{
            workspaceId = 'ws-1'; from = '2026-12-16T00:00:00Z'; to = '2026-12-17T00:00:00Z'
            generatedAt = '2026-12-17T09:12:00Z'; stepMinutes = 15; totalEvents = 1; embeddedEvents = 1
            truncated = $false; fullValues = $false; gatewayFilter = @()
        }
        dims       = [ordered]@{ action = @('Blocked'); rule = @('949110'); ip = @('203.0.113.5'); host = @('h'); uri = @('/'); gateway = @('g'); policy = @('p') }
        facts      = [ordered]@{ t = @(29956860); action = @(0); rule = @(0); ip = @(0); host = @(0); uri = @(0); gateway = @(0); policy = @(0); n = @(1) }
        events     = @([ordered]@{ t = '2026-12-16T09:16:07Z'; message = 'x</script><b>' })
        candidates = @()
    }
    $script:file = New-WafDashboardHtml -Model $model -OutputPath 'TestDrive:/out/d.html'
    $script:html = [IO.File]::ReadAllText($file.FullName)

    function Get-ScriptJson([string]$Attributes) {
        $match = [regex]::Match($html, "<script $Attributes>(.*?)</script>", 'Singleline')
        $match.Success | Should -BeTrue -Because "a <script $Attributes> block exists"
        $match.Groups[1].Value | ConvertFrom-Json
    }
}

Describe 'New-WafDashboardHtml' {
    It 'returns the written file' {
        $file | Should -BeOfType [System.IO.FileInfo]
        $file.FullName | Should -Be (Join-Path $TestDrive 'out/d.html' | ForEach-Object { [IO.Path]::GetFullPath($_) })
        $file.Exists | Should -BeTrue
    }

    It 'writes UTF-8 without BOM' {
        $bytes = [IO.File]::ReadAllBytes($file.FullName)
        $bytes[0..2] | Should -Not -Be @(0xEF, 0xBB, 0xBF)
    }

    It 'replaces all placeholders' {
        $html | Should -Not -Match '\{\{(TITLE|STYLES|IMPORTMAP|DATA)\}\}'
    }

    It 'escapes the closing script tag inside the embedded data' {
        $html | Should -Not -Match '</script><b>'
        $data = Get-ScriptJson 'id="waf-data" type="application/json"'
        @($data.events)[0].message | Should -BeExactly 'x</script><b>'
        $data.meta.workspaceId | Should -Be 'ws-1'
    }

    It 'maps app modules to data: URLs and pins CDN modules with integrity' {
        $map = Get-ScriptJson 'type="importmap"'
        $map.imports.'#app/main.js' | Should -BeLike 'data:text/javascript;base64,*'
        $preactUrl = $map.imports.preact
        $preactUrl | Should -BeLike 'https://cdn.jsdelivr.net/npm/preact@11.3.0/*'
        $map.integrity.$preactUrl | Should -BeLike 'sha384-*'
        $map.integrity.($map.imports.'preact/hooks') | Should -BeLike 'sha384-*'
        $map.integrity.($map.imports.htm) | Should -BeLike 'sha384-*'
    }

    It 'loads ECharts with integrity' {
        $html | Should -Match '<script src="https://cdn\.jsdelivr\.net/npm/echarts@6\.1\.0/[^"]+" integrity="sha384-[^"]+" crossorigin="anonymous"></script>'
    }

    It 'inlines the stylesheets' {
        $html | Should -Match '#0b1020'
    }
}

Describe 'New-WafDashboardHtml with HTML comment sequences in the data' {
    It 'keeps angle brackets and ampersands out of the embedded JSON and round-trips them' {
        $value = '/x<!--<script>&amp;'
        $model.events = @([ordered]@{ t = '2026-12-16T09:16:07Z'; message = $value })
        $file = New-WafDashboardHtml -Model $model -OutputPath 'TestDrive:/out/e.html'
        $script:html = [IO.File]::ReadAllText($file.FullName)

        $json = [regex]::Match($html, '<script id="waf-data" type="application/json">(.*?)</script>', 'Singleline').Groups[1].Value
        $json | Should -Not -Match '[<>&]'
        @((Get-ScriptJson 'id="waf-data" type="application/json"').events)[0].message | Should -BeExactly $value
    }
}
