BeforeAll {
    $script:kql = Get-Content -Raw -Path "$PSScriptRoot/../../src/kql/WafEvents.kql"
}

Describe 'WafEvents.kql UriPath' {
    # The dashboard filters URIs by uriPath() in src/template/app/filter.js: path without
    # scheme, host and query, '/' when empty. The KQL dimension must yield the same value.
    It 'extracts the path like the dashboard for <Uri>' -TestCases @(
        @{ Uri = '/cart?x=1'; Path = '/cart' }
        @{ Uri = 'http://shop.example/cart?x=1'; Path = '/cart' }
        @{ Uri = 'https://shop.example'; Path = '/' }
        @{ Uri = ''; Path = '/' }
        @{ Uri = '/api/v1/import?source=https://partner.example/feed.xml'; Path = '/api/v1/import' }
    ) {
        param($Uri, $Path)
        $match = [regex]::Match($kql, 'UriPath = iff\(isempty\(UriRest\), "/", UriRest\)')
        $match.Success | Should -BeTrue
        $pattern = [regex]::Match($kql, 'UriRest = extract\(@"([^"]+)", 1, RequestUri\)').Groups[1].Value
        $pattern | Should -Not -BeNullOrEmpty
        $rest = [regex]::Match($Uri, $pattern).Groups[1].Value
        $actual = if ($rest) { $rest } else { '/' }
        $actual | Should -Be $Path
    }
}
