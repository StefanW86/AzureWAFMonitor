# AzureWAFMonitor

`Export-WafDashboard.ps1` liest Application-Gateway-WAF-Logs aus Log Analytics und erzeugt ein eigenständiges HTML-Dashboard: Cross-Filter, FP-Kandidaten, Terraform-Exclusions. Stack: PowerShell 5.1/7, Pester 5, Preact+htm, ECharts (CDN), Playwright, Biome.

| Zweck | Befehl |
|---|---|
| Install | `npm ci` · `pwsh -NoProfile -File tools/Install-DevDependencies.ps1` |
| Demo | `pwsh -NoProfile -File ./Export-WafDashboard.ps1 -SampleData -OutputPath ./out/demo.html` |
| Prüfen (Lint, Pester pwsh+5.1, node --test, E2E) | `pwsh -NoProfile -File tools/Invoke-Check.ps1 [-Files <pfade>] [-E2E desktop\|all]` |
| E2E einzeln | `npx playwright test <datei> --project=desktop --reporter=line` |

- E2E: Playwright öffnet `file://`-HTMLs aus `.e2e/` (erzeugt per `globalSetup`), CDN wird auf `node_modules` umgeleitet. Kein Server, keine DB.
- Test-Geräte: `desktop` 1440×900; Randgeräte `narrow` 1280×800 und `wide` 1920×1080. Nur Desktop-Chromium, nur Dark Theme.
- Design: https://claude.ai/artifact/Er3kJ7Z9toioekUyUSfFLX (Seiten `p0001`, `p0002`) · Specs: `docs/specs/0001-…`, `docs/specs/0002-dashboard-filter-paging-blockgrund.md`
- `.ps1` als UTF-8 mit BOM (5.1). Code und Kommentare auf Englisch, Meldungen und UI auf Deutsch.
- Integrationstest gegen Log Analytics nur mit `$env:WAF_TEST_WORKSPACE_ID`.
- Integration: main, merge
- Nicht im Umfang: Front Door, Schreiben in Azure, andere Snippet-Formate, Mobile, Offline-HTML.
- Akzeptierte Risiken: CDN-Abhängigkeit (SRI-gesichert), IPs und URIs im HTML; KQL-Spaltenannahmen ohne echten Workspace geprüft.
