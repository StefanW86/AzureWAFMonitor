# 0001 – Spec: WAF-False-Positive-Dashboard aus Log Analytics

- **Status:** In Progress · **Datum:** 2026-12-17
- **Quelle:** [Plan 0001](../plans/0001-waf-false-positive-dashboard.md) · **Fortschritt:** [tasks.json](0001-waf-false-positive-dashboard.tasks.json)
- **Größe:** groß (8 Aufgaben, neues Projekt, externe Integration Log Analytics, > 800 Zeilen) → Orchestrator + Subagenten
- **Umsetzung:** Skill `stefan:implement`, Branch `feature/0001-waf-false-positive-dashboard`
- **Vorab vom Nutzer:** keine zwingend. Optional eine Workspace-ID mit App-Gateway-WAF-Logs und Leserechten als Umgebungsvariable `WAF_TEST_WORKSPACE_ID` für den Integrationstest (T02). Ohne sie bleiben die KQL-Annahmen (Abschnitt 7) bis zum ersten echten Lauf unbelegt.

## 1. Umfang
Das PowerShell-Skript `Export-WafDashboard.ps1` liest Application-Gateway-WAF-Logs eines Zeitraums aus einem Log Analytics Workspace. Daraus erzeugt es eine einzelne HTML-Datei mit Cross-Filter-Dashboard, FP-Kandidaten mit begründetem Score und Terraform-Vorschlägen.
**Nicht im Umfang:** Front Door und andere WAF-Typen, Schreiben in Azure bzw. Lesen der WAF-Policy, Snippets außer Terraform, mehrere Workspaces pro Lauf, Mobile und Tablet, Mehrsprachigkeit, Zeitplanung und Alarmierung, Offline-Betrieb des HTML (CDN ist erlaubt).
**Bewusst akzeptierte Risiken:**
- Das HTML lädt Bibliotheken von `cdn.jsdelivr.net`. Abgesichert ist das durch feste Versionen und SRI-Hashes.
- Das HTML enthält Client-IPs und URIs. Matched Values werden standardmäßig gekürzt bzw. maskiert.
- Die KQL-Normalisierung ist nur gegen die Microsoft-Doku und Fixtures geprüft (siehe Abschnitt 7).

## 2. Stack, Plattformen, Struktur
- PowerShell 5.1 und 7.x. Module: `Az.Accounts` ≥ 3.0, `Az.OperationalInsights` ≥ 3.0 (aktuell 3.4.1).
- Tests: Pester `[5.0,6.0)` (läuft unter `pwsh` und `powershell.exe`), PSScriptAnalyzer 1.25.
- Frontend: Preact 11.3.0, htm 3.1.1, Apache ECharts 6.1.0, alle per jsDelivr. Eigenes CSS ohne UI-Bibliothek.
- JS-Werkzeuge: Node 24, `node --test` für JS-Logik, Biome 2 für Lint und Format, Playwright 1.66 für E2E.
- **Zielsysteme:** Windows mit PowerShell 5.1 oder PowerShell 7.x (auch macOS/Linux) und Internetzugang zu Azure. Interaktive Ausführung durch Nutzer mit der Rolle Log Analytics Reader.
- **Plattformen (Dashboard):** Desktop-Browser, Datei lokal geöffnet (`file://`).
- **Test-Geräte:** Playwright Chromium `desktop` 1440×900. Randgeräte `narrow` 1280×800 und `wide` 1920×1080, nur für Layout-Prüfungen.
- **Projektstruktur** (legt T01 an):
```
Export-WafDashboard.ps1           Einstieg (dünn): Parameter → Invoke-WafDashboardExport, Fehler → Meldung + exit 1
src/ps/<Verb-Noun>.ps1            je Funktion eine Datei, vom Einstieg und von Tests dot-sourced
src/kql/*.kql                     KQL-Bausteine (WafEvents.kql = normalisierte Quelle, von allen Abfragen vorangestellt)
src/data/RuleGroups.psd1          Regel-ID-Präfix → Gruppenname je Regelsatz
src/template/dashboard.html       HTML-Rahmen mit Platzhaltern {{IMPORTMAP}} {{STYLES}} {{DATA}} {{TITLE}}
src/template/styles/*.css         je Komponente eine Datei, alphabetisch eingebettet
src/template/app/*.js             ES-Module, untereinander per "#app/<datei>.js" importiert
tests/unit/*.Tests.ps1            Pester (Mocks für Az-Cmdlets)  · tests/fixtures/  Query-Ergebnisse und Modelle als JSON
tests/js/*.test.js                node --test für reine JS-Logik
tests/e2e/*.spec.js               Playwright · tests/e2e/build-dashboards.ps1 erzeugt Test-HTMLs nach .e2e/
tests/integration/*.Tests.ps1     nur mit WAF_TEST_WORKSPACE_ID, sonst übersprungen
tools/Invoke-Check.ps1            Prüfskript · tools/New-ReleaseZip.ps1  Lieferpaket
package.json                      "imports": {"#app/*": "./src/template/app/*"}, devDeps preact/htm/echarts in denselben Versionen
```

| Zweck | Befehl |
|---|---|
| Install | `npm ci` und `pwsh -NoProfile -File tools/Install-DevDependencies.ps1` (Pester, PSScriptAnalyzer für pwsh und powershell.exe, Playwright Chromium) |
| Dev (Demo-HTML) | `pwsh -NoProfile -File ./Export-WafDashboard.ps1 -SampleData -OutputPath ./out/demo.html` |
| Alle Tests / Einzeltest | `pwsh -NoProfile -File tools/Invoke-Check.ps1` / `pwsh -NoProfile -c "Invoke-Pester -Path tests/unit/<Datei>.Tests.ps1 -Output Normal"`, `node --test tests/js/<datei>.test.js`, `npx playwright test tests/e2e/<datei>.spec.js --project=desktop --reporter=line` |
| Lint / Format | `pwsh -NoProfile -c "Invoke-ScriptAnalyzer -Path <datei> -Settings ./PSScriptAnalyzerSettings.psd1"` / `npx biome check <dateien>` |
| Build | keiner. Die Test-HTMLs erzeugt `tests/e2e/build-dashboards.ps1`, das Playwright als `globalSetup` aufruft |
| E2E | `npx playwright test --reporter=line` (alle Projekte) |
| E2E-Daten zurücksetzen / abräumen | `pwsh -NoProfile -c "Remove-Item -Recurse -Force .e2e, out, test-results -ErrorAction SilentlyContinue"` |
| Prüfen (alles in einem Aufruf) | `pwsh -NoProfile -File tools/Invoke-Check.ps1 [-Files <pfade>] [-E2E desktop\|all]` |

`Invoke-Check.ps1` führt in dieser Reihenfolge aus:
1. PSScriptAnalyzer und `biome check`, nur für geänderte bzw. übergebene Dateien.
2. Pester unter `pwsh` und unter `powershell.exe`.
3. `node --test tests/js`.
4. Playwright: Standard `--project=desktop`; `-E2E all` nimmt alle Projekte.

Ausgegeben werden nur Fehler und je Stufe eine Zusammenfassung. Der Exit-Code ist ≠ 0, sobald eine Stufe fehlschlägt.

## 3. Datenmodell

### 3a. Normalisierte Event-Quelle (`src/kql/WafEvents.kql`)
`union isfuzzy=true` über diese beiden Quellen:
- `AzureDiagnostics | where Category == "ApplicationGatewayFirewallLog"`, mit `column_ifexists()` für jede `_s`/`_g`-Spalte.
- `AGWFirewallLogs`.

Gefiltert wird auf `TimeGenerated between (From .. To)`, optional auf `Gateway in (...)`. Spalten:

| Spalte | AzureDiagnostics | AGWFirewallLogs |
|---|---|---|
| TimeGenerated | TimeGenerated | TimeGenerated |
| Gateway | letztes Segment von `_ResourceId`, kleingeschrieben | dto. |
| Policy | letztes Segment von `policyId_s`, sonst `"(Gateway-Policy)"` | `PolicyId` dto. |
| Host, ClientIp, Uri | hostname_s, clientIp_s, requestUri_s | Hostname, ClientIp, RequestUri |
| UriPath | Uri ohne `?…` | dto. |
| RuleSetType, RuleSetVersion | ruleSetType_s, ruleSetVersion_s | RuleSetType, RuleSetVersion |
| RuleId, RuleGroup | ruleId_s, ruleGroup_s | RuleId, `""` (Gruppe ergänzt die PS-Seite per `RuleGroups.psd1`) |
| Action, Message | action_s, Message | Action, Message |
| Data, Detail | details_data_s, details_message_s | DetailedData, DetailedMessage |
| TransactionId | transactionId_g | TransactionId |

Abgeleitete Spalten:
- **MatchVar, Selector, MatchValue:** aus `Data` per `found within ([A-Z_]+)(?::([^:]*))?: (.*)$`, sonst aus `Detail` per ` at ([A-Z_]+)(?::([^.]*))?\.?$`. Ohne Treffer leer.
- **AnomalyScore:** `toint(extract(@"Total (Inbound )?Score: (\d+)", 2, Message))`.
- **SelectorKey:** `replace_regex(Selector, @"([0-9a-fA-F-]{6,}|\d+)$", "*")`.
- **Dubletten:** Sind beide Tabellen befüllt, zählen Events mit gleichem TransactionId, RuleId, Action, MatchVar, Selector und TimeGenerated nur einmal.

### 3b. Abfrage-Ergebnisse (Vertrag zwischen T02, T03 und `New-WafSampleData`)
Jede Abfrage beginnt mit dem Inhalt von `WafEvents.kql`.
- **Facts** (in Zeitscheiben, additiv): `summarize Count=count() by Bucket=bin(TimeGenerated, <Step>), Action, RuleId, ClientIp, Host, UriPath, Gateway, Policy`. Der Step ergibt sich aus der Zeitraumlänge: ≤ 1 Tag 5 min, ≤ 7 Tage 1 h, sonst 6 h.
- **Candidates** (ein Lauf über den ganzen Zeitraum):
  - Filter: `isnotempty(MatchVar)` und `isnull(AnomalyScore)`.
  - `summarize Events=count(), Requests=dcount(TransactionId), BlockedRequests=dcountif(TransactionId, TransactionId in (blocked)), Ips=dcount(ClientIp), Uris=dcount(UriPath), Hosts=dcount(Host), ActiveHours=dcount(bin(TimeGenerated,1h)), Selectors=dcount(Selector), SampleValues=make_set(MatchValue,3), SampleUris=make_set(UriPath,5), IpList=make_set(ClientIp,1000) by Policy, Gateway, RuleSetType, RuleSetVersion, RuleId, RuleGroup, MatchVar, SelectorKey`.
  - `blocked` sind die TransactionIds mit `Action == "Blocked"`.
- **IpRules** (ganzer Zeitraum): `where isnull(AnomalyScore) | summarize Rules=dcount(RuleId) by ClientIp`.
- **Events** (in Zeitscheiben, neueste zuerst, bis MaxEvents): `project TimeGenerated, Action, RuleId, RuleGroup, ClientIp, Host, Uri, Gateway, Policy, TransactionId, MatchVar, Selector, MatchValue, Message, AnomalyScore, RuleSetType, RuleSetVersion`.

### 3c. Dashboard-Modell (JSON in `<script id="waf-data" type="application/json">`)
```json
{ "meta": { "workspaceId": "…", "from": "ISO-UTC", "to": "ISO-UTC", "generatedAt": "ISO-UTC", "stepMinutes": 60,
            "totalEvents": 212480, "embeddedEvents": 50000, "truncated": true, "fullValues": false, "gatewayFilter": [] },
  "dims":  { "action": ["Blocked","Matched"], "rule": ["942100"], "ip": [], "host": [], "uri": [], "gateway": [], "policy": [] },
  "facts": { "t": [<epoch-min>], "action": [<idx>], "rule": [<idx>], "ip": [<idx>], "host": [<idx>], "uri": [<idx>], "gateway": [<idx>], "policy": [<idx>], "n": [<count>] },
  "events": [ { "t": "ISO-UTC", "action": "Matched", "ruleId": "942100", "ruleGroup": "SQLI", "ip": "…", "host": "…", "uri": "…",
                "gateway": "…", "policy": "…", "tx": "…", "matchVar": "REQUEST_COOKIES", "selector": "sessionId", "value": "<gekürzt>",
                "message": "…", "score": null, "candidateId": "c3" } ],
  "candidates": [ { "id": "c3", "policy": "…", "gateway": "…", "ruleSetType": "Microsoft_DefaultRuleSet", "ruleSetVersion": "2.1",
                    "ruleId": "942100", "ruleGroup": "SQLI", "matchVar": "REQUEST_COOKIES", "selectorKey": "sessionId", "selectors": 1,
                    "events": 3112, "requests": 1090, "blockedRequests": 612, "ips": 120, "uris": 38, "hosts": 1,
                    "sampleValues": ["…"], "sampleUris": ["…"], "ipList": ["…"], "score": 0.95, "level": "hoch",
                    "factors": [ { "label": "120 verschiedene Client-IPs", "strength": "stark" } ],
                    "solution": { "kind": "exclusion", "reason": "…", "hcl": "exclusion { … }",
                                  "alternatives": [ { "title": "…", "description": "…", "hcl": "…" } ] } } ] }
```
- `facts` ist spaltenweise gespeichert; Indizes verweisen in `dims`.
- `solution.kind` ist `exclusion` oder `alternatives`. Bei `exclusion` ist `alternatives` leer, bei `alternatives` ist `hcl` leer.

## 4. Schnittstellen
- **`Export-WafDashboard.ps1`** (CmdletBinding, Hilfe auf Englisch, Meldungen auf Deutsch).
  - Parameter:
    - `-WorkspaceId` (GUID, Pflicht außer bei `-SampleData`)
    - `-Last` (Muster `^\d+[hd]$`, 1h–90d, Standard `24h`)
    - `-From`/`-To` (DateTime; ohne Offset gilt Lokalzeit, intern UTC)
    - `-GatewayName` (string[])
    - `-MaxEvents` (1–500000, Standard 50000)
    - `-IncludeFullValues`, `-SampleData` (Switches)
    - `-OutputPath` (Standard `./waf-dashboard_<yyyyMMdd-HHmm>.html`)
  - Bei Erfolg: Ausgabe des Pfads als `[System.IO.FileInfo]`, Exit-Code 0.
  - Bei Fehler: eine deutsche Meldung per `Write-Error`, Exit-Code 1, keine Datei.
- **Azure:**
  - Anmeldung: `Get-AzContext` ist leer → `Connect-AzAccount`.
  - Abfrage: `Invoke-AzOperationalInsightsQuery -WorkspaceId -Query -Wait 600` ohne `-Timespan`; der Zeitraum steht als `datetime()`-Literal im KQL.
  - Limits: 500.000 Zeilen, ca. 64 MB, max. 10 min, 429 bei Last.

## 5. Anforderungen

**Aufruf und Ausgabe**
- **REQ-01** Das Skript ist aufrufbar wie in Abschnitt 4 beschrieben und läuft unter PS 5.1 und 7.x. Es schreibt genau eine UTF-8-HTML-Datei ohne BOM und gibt deren Pfad aus.
- **REQ-02** Zeitraum:
  - `-Last` und `-From`/`-To` schließen sich aus. Nur eins von `-From`/`-To`, `-From ≥ -To`, ein `-Last`-Format außerhalb des Musters oder `-To` in der Zukunft → Abbruch mit Meldung.
  - Ohne Angabe gilt `-Last 24h`.

**Vorab-Checks und Fehler**
- **REQ-03** Vorab-Checks mit Meldung und Exit-Code 1 bei:
  - fehlendem Modul (Meldung nennt `Install-Module Az.OperationalInsights -Scope CurrentUser` bzw. `Az.Accounts`),
  - abgebrochener Anmeldung,
  - Workspace nicht gefunden (Meldung nennt die ID),
  - fehlender Berechtigung (Meldung nennt die Rolle „Log Analytics Reader“).

  Vorübergehende Fehler (429, 5xx, Timeout) werden bis zu 3-mal mit 2/4/8 s Pause wiederholt, danach Abbruch mit Meldung.
- **REQ-04** Zeitscheiben und Kürzung:
  - Facts und Events werden in Zeitscheiben von höchstens 1 Tag abgefragt. Meldet eine Scheibe Kürzung (Teilergebnis bzw. Zeilenlimit), wird sie halbiert und neu abgefragt, bis 5 min erreicht sind; dann Abbruch mit Meldung.
  - Events werden höchstens bis `-MaxEvents` geladen, neueste zuerst. Ein Neustart erzeugt keine Dubletten: Das Modell entsteht immer neu.
- **REQ-05** Logs werden aus beiden Tabellen gelesen, normalisiert und dedupliziert (Abschnitt 3a). Eine fehlende Tabelle ist kein Fehler.
- **REQ-06** `-GatewayName` grenzt alle Abfragen auf diese Gateways ein (ohne Unterscheidung der Groß- und Kleinschreibung).
- **REQ-07** Ohne Daten im Zeitraum entsteht trotzdem ein Dashboard im Leerzustand. Der Hinweis nennt Diagnoseeinstellung, Policy-Zuordnung und Zeitraum (Artboard `Empty`).

**Werte und Demo**
- **REQ-08** Matched Values (`events[].value`, `candidates[].sampleValues`):
  - werden auf 40 Zeichen + „…“ gekürzt,
  - werden durch `***` ersetzt, wenn Selector oder MatchVar (Groß/Klein egal) `password`, `passwd`, `pwd`, `token`, `secret`, `authorization`, `apikey` oder `api-key` enthält.

  `-IncludeFullValues` hebt beides auf (`meta.fullValues = true`). IPs und URIs bleiben unverändert.
- **REQ-09** `-SampleData` erzeugt ohne Azure-Zugriff ein Dashboard aus festen Beispieldaten. Sie liegen im Format von Abschnitt 3b vor und decken ab:
  - 2 Gateways und 3 Policies,
  - die Aktionen Blocked, Matched und Detected,
  - einen exkludierbaren Kandidaten, einen mit variierendem Selector, einen mit `REQUEST_URI` und einen Angreifer-Kandidaten,
  - `truncated = true`.

**FP-Kandidaten**
- **REQ-10** FP-Score je Kandidat, auf 2 Stellen gerundet:
  - Formel: `0,35·fIp + 0,15·fBreite + 0,20·fZeit + 0,30·fHarmlos`.
  - `fIp = min(1, ln(Ips)/ln(50))`, bei Ips = 1 ist `fIp = 0`.
  - `fBreite = min(1, (Uris + Hosts − 2)/10)`.
  - `fZeit = min(1, ActiveHours / Stunden des Zeitraums)`.
  - `fHarmlos = 1 − Mittel über IpList von min(1, (Rules(ip) − 1)/9)`.
  - Stufen: ≥ 0,70 `hoch` („wahrscheinlich False Positive“), ≥ 0,40 `mittel`, sonst `niedrig` („wahrscheinlich Angriff“).
  - `factors` nennt alle vier Faktoren mit Klartext (z. B. „120 verschiedene Client-IPs“, „38 URIs auf 1 Host“, „aktiv in 20 von 24 Stunden“, „Ø 1,4 Regeln je beteiligter IP“) und der Stärke `stark` (≥ 0,66), `mittel` (≥ 0,33) oder `schwach`.
- **REQ-11** Exclusion-Vorschlag. Zuordnung MatchVar → `match_variable`, und zwar für OWASP ≥ 3.2, `Microsoft_DefaultRuleSet` und `Microsoft_BotManagerRuleSet`:

  | MatchVar | match_variable |
  |---|---|
  | `ARGS`, `ARGS_GET`, `ARGS_POST` | `RequestArgValues` |
  | `ARGS_NAMES`, `ARGS_GET_NAMES`, `ARGS_POST_NAMES` | `RequestArgKeys` |
  | `REQUEST_COOKIES` | `RequestCookieValues` |
  | `REQUEST_COOKIES_NAMES` | `RequestCookieKeys` |
  | `REQUEST_HEADERS` | `RequestHeaderValues` |
  | `REQUEST_HEADERS_NAMES` | `RequestHeaderKeys` |

  - Operator `Equals` mit dem Selector. Bei `Selectors > 1` und SelectorKey mit `*` am Ende: `StartsWith` mit dem Präfix vor `*`, wenn er ≥ 3 Zeichen hat.
  - Eingegrenzt per `excluded_rule_set { type, version, rule_group { rule_group_name, excluded_rules = ["<RuleId>"] } }`.
  - OWASP < 3.2: `RequestArgNames`, `RequestCookieNames` bzw. `RequestHeaderNames` ohne `excluded_rule_set`. `reason` weist darauf hin, dass die Exclusion dann für alle Regeln gilt.
  - Das HCL ist von `terraform fmt` nicht veränderbar (2-Leerzeichen-Einzug, ausgerichtete `=`).
- **REQ-12** Nicht exkludierbar sind:
  - jede andere MatchVar (u. a. `REQUEST_URI`, `REQUEST_FILENAME`, `REQUEST_BODY`, `XML`, `FILES`, `TX`),
  - ein leerer Selector,
  - ein variierender Selector ohne Präfix ≥ 3 Zeichen.

  Dann gilt `kind = alternatives` mit `reason` und Alternativen, die engste zuerst:
  1. Per-URI-Policy, nur wenn `Uris ≤ 3`: eine neue `azurerm_web_application_firewall_policy` mit `rule_group_override` für diese Regel und einem Kommentar mit den Pfaden.
  2. `rule_group_override { rule { id, enabled = false } }` in der bestehenden Policy.
  3. Custom Rule `Allow` auf `RequestUri BeginsWith <Pfad>`, mit Warnhinweis „umgeht alle Managed Rules“.
- **REQ-13** Rule-Group-Namen:
  - aus `RuleGroup` des Logs, sonst aus `RuleGroups.psd1` per Präfix der Regel-ID, je Regelsatz:
    - DRS: 911 METHOD-ENFORCEMENT, 920 PROTOCOL-ENFORCEMENT, 921 PROTOCOL-ATTACK, 930 LFI, 931 RFI, 932 RCE, 933 PHP, 934 NODEJS, 941 XSS, 942 SQLI, 943 FIX, 944 JAVA, 99005 MS-ThreatIntel-WebShells;
    - OWASP: `REQUEST-<prefix>-…`, z. B. `REQUEST-942-APPLICATION-ATTACK-SQLI`.
  - Unbekannt → Kandidat bekommt `kind = alternatives` mit dem Grund „Regelgruppe unbekannt“.
  - Ausgeschlossen sind Anomaly-Auswertungsregeln (`AnomalyScore` gesetzt, Regel 949110/959100/980xxx bzw. RuleId 0).

**Dashboard: Kopf, Filter, Übersicht**
- **REQ-14** Kopf:
  - Titel „WAF Monitor“ mit Workspace-ID, Zeitraum und Erzeugungszeit.
  - Umschalter UTC/Lokalzeit (Standard UTC) für alle angezeigten Zeiten.
- **REQ-15** Cross-Filter:
  - Ein Klick auf einen Eintrag der Top-Listen, eine Aktion, eine IP bzw. URI in Tabellen oder ein Gateway, eine Policy oder einen Host in der Filterleiste setzt einen Filter-Chip.
  - Gleiche Dimension: Werte verbinden sich mit ODER. Verschiedene Dimensionen: UND.
  - Chip × entfernt den Filter, „Alle zurücksetzen“ entfernt alle.
  - Alle Ansichten (Kacheln, Zeitachse, Top-Listen, Events, FP-Kandidaten) zeigen nur Gefiltertes.
  - FP-Kandidaten filtern nach Regel, Gateway, Policy und IP (enthält). Ihre Kennzahlen bleiben die des ganzen Zeitraums; die Ansicht sagt das.
- **REQ-16** Filter, Zeitbereich, Zeitzone und geöffneter Dialog stehen im URL-Hash (`#f=rule:942100,ip:1.2.3.4&t=<von>-<bis>&tz=local&cand=c3&tx=<id>`). Laden mit Hash stellt die Ansicht wieder her; ungültige Teile werden ignoriert.
- **REQ-17** Kacheln über Facts, gefiltert:
  - Events gesamt,
  - Blocked, Matched und Detected (je Summe der Events dieser Aktion),
  - verschiedene Client-IPs,
  - verschiedene Regeln.

  Die Zahlen werden deutsch formatiert (`8.412`).
- **REQ-18** Zeitachse:
  - gestapelte Balken je Bucket nach Aktion,
  - Brush-Auswahl setzt den Zeitfilter-Chip,
  - Legende mit Aktionen.
- **REQ-19** Top-Listen für Regeln, Client-IPs, Hosts und URIs:
  - je 10 Einträge mit Balken und Anzahl,
  - Balkenfarbe nach überwiegender Aktion,
  - Klick auf die ganze Zeile setzt den Filter.
- **REQ-20** Hinweis bei `meta.truncated`: „Eventliste gekürzt: X von Y Events eingebettet. Kacheln, Zeitachse, Top-Listen und FP-Kandidaten beruhen auf allen Events.“
- **REQ-21** Leerzustand:
  - bei leeren Facts der Hinweis aus REQ-07,
  - bei Filtern ohne Treffer „Keine Events für diese Filter“ mit dem Button „Filter zurücksetzen“.

**Dashboard: Suche und Details**
- **REQ-22** Eventsuche:
  - Freitext (ohne Unterscheidung der Groß- und Kleinschreibung) über IP, Host, URI, Regel, Meldung und Selector der eingebetteten Events, kombiniert mit den Filtern.
  - Suchen per Enter oder Button; Trefferzahl wird angezeigt.
  - Tabelle mit den neuesten 200 Treffern und dem Hinweis bei mehr.
  - Klick auf eine Zeile öffnet das Request-Detail.
- **REQ-23** Request-Detail-Dialog für alle eingebetteten Events derselben TransactionId:
  - Kopf mit Anomaly Score und blockiert ja/nein, Policy, Gateway, Zeit, Client-IP (klickbar → Filter), Host und URI.
  - Tabelle mit Aktion, Regel, Gruppe, gematchter Variable (`MatchVar:Selector = value`), Meldung und Link auf den FP-Kandidaten.
  - Schließen per ×, Button oder Esc.

**Dashboard: FP-Kandidaten und Terraform**
- **REQ-24** FP-Kandidaten-Tabelle, nach Score absteigend:
  - Spalten: Auswahl-Checkbox, Score-Badge, Regel/Gruppe, `MatchVar : SelectorKey` (bei `selectors > 1` „N Varianten“), Requests, IPs, URIs, Policy.
  - Lösung: „Exclusion“, „StartsWith“, „Nicht exkludierbar“ bzw. bei `niedrig` „Wahrscheinlich Angriff“.
  - Klick auf die Zeile öffnet den Detaildialog.
- **REQ-25** FP-Detaildialog:
  - Score mit Faktoren, Beispielwerte (mit Hinweis auf die Kürzung, falls aktiv), Beispiel-URIs.
  - Link „Events im Dashboard filtern“ setzt die Filter Regel und Policy und schließt den Dialog.
  - Lösung: bei `exclusion` das HCL; bei `alternatives` der Grund und die Alternativen als Radiogruppe (engste vorausgewählt) mit dem HCL der gewählten.
  - Kopier-Button kopiert das angezeigte HCL in die Zwischenablage und meldet „Kopiert“.
  - Checkbox „Für den Sammel-Block auswählen“.
- **REQ-26** Auswahl und Sammel-Block:
  - Auswahl (Kandidat + gewählte Alternative) in `localStorage` unter `waf-sel:<workspaceId>:<generatedAt>`.
  - Button „N ausgewählt · Terraform-Block anzeigen“, ab 1 Auswahl aktiv.
  - Der Dialog hat einen Reiter je Policy mit Anzahl, die ausgewählten Kandidaten (entfernbar) und den Block. Der Block besteht aus:
    - Kopfkommentar `# <policy> · N Exclusions · erzeugt <Datum>`,
    - den Exclusion-HCLs, getrennt durch Leerzeilen,
    - danach unter `# Alternativen` die HCLs der gewählten Alternativen.
  - Buttons „Block kopieren“ und „Auswahl leeren“.

**Lieferung**
- **REQ-27** Lieferpaket per `tools/New-ReleaseZip.ps1`: `dist/AzureWAFMonitor-<version>.zip` mit `Export-WafDashboard.ps1`, `src/` und `README.md`, ohne Tests und ohne `node_modules`. Die README (deutsch) enthält:
  - Voraussetzungen (Module, Rolle),
  - Aufrufbeispiele aller Parameter,
  - einen Datenschutzhinweis,
  - die Prüfliste für die Diagnoseeinstellung.

## 6. UI
- **Design:** https://claude.ai/artifact/Er3kJ7Z9toioekUyUSfFLX#page-p0001
- **Stil:** Grund `#0b1020`, Panels `#111833` mit Border `#1e2a4a`, Radius 10 px (Dialoge 14 px auf `#0f1630`, Overlay `#060912` mit 85 % Deckkraft).
  - Text `#e6e9f2`, gedämpft `#9aa3b8`, Links und Chips `#93b4ff`/`#1d2a52`, Primärbutton `#2b6cf0`.
  - Aktionen: Blocked `#e5484d` (Badge `#7f1d1d`/`#fecaca`), Matched `#d9951c` (Badge `#4a3507`/`#fde0a0`), Detected `#3b82f6` (Badge `#13305e`/`#bcd4ff`), andere `#8a94ad`.
  - Score-Badges: hoch `#123d2a`/`#8ee6b4`, mittel `#3a2e0c`/`#f5d48a`, niedrig `#3b1418`/`#ffb3b6`.
  - Schriften: Inter (UI) und JetBrains Mono (IPs, Regeln, URIs, HCL) über Google Fonts.
  - Abstände 12–20 px; Inhaltsbreite max. 1280 px.
- **Abweichungen vom Mockup (bewusst, laut Log-Schema):**
  - Aktionen heißen Blocked/Matched/Detected statt AnomalyScoring/Log; die Kachel heißt „Matched“ bzw. „Detected“ statt „Anomaly-Scoring-Events“ und „Nur geloggt“.
  - Exclusions nutzen `*Values`/`*Keys` statt `*Names`.
  - Der Faktor „Wert-Muster GUID“ entfällt.
- **Komponenten:** eigene Bausteine
  - Button (primär/sekundär/Text/Icon mit `aria-label`), Chip, Badge, Panel, Tabelle (`<table>`), nativer `<select>`, Checkbox, Radiogruppe,
  - Dialog (`<dialog>` mit `showModal()`, Esc schließt, Fokus zurück), Reiter (`role=tablist`), Codeblock (`<pre>`),
  - Zeitachse per ECharts (`bar` gestapelt, `brush` in x-Richtung, Theme passend zu den Farben oben).
  - Icons: Inline-SVG wie im Mockup.
- **Ansichten:**
  - **Dashboard** (`project/Main.dc.html`), von oben nach unten: Kopf · Filterleiste · Kürzungshinweis · 6 Kacheln · Zeitachse · 4 Top-Listen · FP-Kandidaten · Eventsuche. Ganze Zeilen in Top-Listen und Tabellen sind klickbar (Hover-Hintergrund `#18213f`, Zeiger).
  - **FP-Detail exkludierbar** (`project/FpDetail.dc.html`) und **nicht exkludierbar** (`project/FpNotExcludable.dc.html`): Dialog 920 px.
  - **Request-Detail** (`project/RequestDetail.dc.html`): Dialog 980 px.
  - **Sammel-Block** (`project/Selection.dc.html`): Dialog 1080 px, links die Liste, rechts der Codeblock.
  - **Leerzustand** (`project/Empty.dc.html`).

## 7. Builder-Entscheidungen
| Thema | Entscheidung | Grund |
|---|---|---|
| Aggregation | In KQL (Facts, Candidates, IpRules); nur Events kommen roh | Statistik über alle Events ohne Massentransfer; `dcount` geht nicht über Scheiben, daher Candidates und IpRules in einem Lauf |
| KQL-Annahmen | `ruleSetType_s`, `ruleSetVersion_s`, `policyId_s`, `ruleGroup_s` und die Data-Formate für Cookies/Header sind laut Doku wahrscheinlich, aber unbelegt → `column_ifexists`, tolerantes Parsing, Integrationstest mit `WAF_TEST_WORKSPACE_ID` | Kein Workspace verfügbar |
| Gruppe in AGWFirewallLogs | fehlt im Schema → Lookup `RuleGroups.psd1` | Microsoft-Doku zu AGWFirewallLogs |
| Exclusion-Variablen | `*Values`/`*Keys` statt `*Names` (ab CRS 3.2) | Microsoft-Empfehlung, per-Regel-Scope erst ab 3.2 |
| JS-Module | `#app/*`-Spezifizierer: im Browser per Importmap auf `data:`-URLs (Base64) der Dateien, in Node per `package.json` `imports` | Eine HTML-Datei, echte Module, Logik mit `node --test` testbar ohne Bundler |
| HCL-Erzeugung | nur in PowerShell (je Kandidat bzw. Alternative), JS fügt nur zusammen | Fachregel an einer Stelle, Pester-testbar |
| CDN in Tests | Playwright leitet `cdn.jsdelivr.net` per `page.route` auf `node_modules` um | Deterministische, netzunabhängige E2E |
| CDN-Absicherung | feste Versionen + `integrity` (SRI) im Importmap bzw. Script-Tag | Supply-Chain-Risiko des HTML |
| JS-Lint | Biome 2 statt ESLint 9 | Ein Werkzeug für Lint und Format, keine Plugin-Konfiguration |
| Pester | 5.x statt 6.x | Projektregel; läuft gesichert unter 5.1 |
| Encoding | `.ps1` UTF-8 mit BOM (deutsche Meldungen, 5.1); HTML UTF-8 ohne BOM | 5.1 liest Dateien ohne BOM als ANSI |
| Sprache Code | Code, Kommentare und Hilfe auf Englisch; Nutzer-Meldungen und UI auf Deutsch | Plan-Entscheidung „Deutsch“ geht der Projektregel für Ausgaben vor |
| Zeitbereich | `datetime()`-Literale im KQL statt `-Timespan` | `-Timespan` ist relativ zu jetzt |
| Kürzung Events | neueste zuerst bis MaxEvents | einfach, aktuelle Probleme zuerst |

## 8. Tests
**Seams:** `Invoke-WafDashboardExport` (Parameter → Datei; `Invoke-AzOperationalInsightsQuery`, `Get-AzContext`, `Connect-AzAccount` und `Get-Module` gemockt), `ConvertTo-WafDashboardModel` (Query-Zeilen → Modell), `New-WafDashboardHtml`, die reinen JS-Module (`#app/filter.js` u. a.) und das erzeugte HTML im Browser.
Ebenen:
- **Unit:** Pester mit festen Fixtures (`tests/fixtures/*.json`) und erwarteten Werten aus dem Testfall; `node --test` für Filter, Hash und Zusammenführen.
- **Integration:** Exit-Code und Datei über `pwsh -File` bzw. `powershell.exe -File` mit `-SampleData`; Log Analytics nur mit `WAF_TEST_WORKSPACE_ID`.
- **E2E:** Playwright auf `file://` der Test-HTMLs.

**Testdaten:**
- `tests/e2e/build-dashboards.ps1` erzeugt als `globalSetup` je Szenario eine Datei in `.e2e/`: `sample.html` aus `-SampleData`, `empty.html` und `full-values.html` aus Fixture-Modellen.
- Tests ändern keine Dateien; `localStorage` ist je Test frisch (neuer Kontext).
- Pester schreibt nur nach `TestDrive:`.
- `.e2e/`, `out/`, `dist/`, `test-results/` und `playwright-report/` stehen in `.gitignore`.
- Es gibt keinen Server und keine DB.

## 9. Aufgaben
| ID | Titel | Abhängig | Datei |
|---|---|---|---|
| T01 | Fundament: Struktur, Prüfskript, Parameter, Modell, HTML-Erzeugung, Demo-Daten | – | [T01](0001-waf-false-positive-dashboard/T01.md) |
| T02 | Log-Analytics-Abfrage: Vorab-Checks, KQL, Zeitscheiben, Retry | T01 | [T02](0001-waf-false-positive-dashboard/T02.md) |
| T03 | FP-Score, Exclusion-Vorschläge, Terraform-HCL | T01 | [T03](0001-waf-false-positive-dashboard/T03.md) |
| T04 | Dashboard-Kern: Kopf, Cross-Filter, Hash, Kacheln, Top-Listen, Leerzustände | T01 | [T04](0001-waf-false-positive-dashboard/T04.md) |
| T05 | Zeitachse mit Brush | T04 | [T05](0001-waf-false-positive-dashboard/T05.md) |
| T06 | Eventsuche und Request-Detail | T03, T04 | [T06](0001-waf-false-positive-dashboard/T06.md) |
| T07 | FP-Kandidaten, Detaildialog, Sammel-Block | T03, T04 | [T07](0001-waf-false-positive-dashboard/T07.md) |
| T08 | Lieferpaket und README | T02, T03 | [T08](0001-waf-false-positive-dashboard/T08.md) |

## 10. Offene Punkte
keine
