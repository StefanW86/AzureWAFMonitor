# 0001 – WAF-False-Positive-Dashboard aus Log Analytics

- **Status:** Accepted
- **Date:** 2026-12-17
- **Design:** https://claude.ai/artifact/Er3kJ7Z9toioekUyUSfFLX#page-p0001 (freigegeben 2026-12-17)

## Intent
Wir betreuen Webanwendungen hinter einem Azure Application Gateway mit WAF, haben aber keinen direkten Zugriff auf die Azure-Umgebung des Kunden. Wenn die Anwendung Fehler zeigt (blockierte Requests), müssen wir sehen können, welche WAF-Regeln gegriffen haben, worauf sie gematcht haben und welche Exclusions die Blocks beheben.

Dafür gibt es ein PowerShell-Skript, das der Kunde (oder jemand mit Leserechten) ausführt. Es liest die WAF-Logs eines Zeitraums aus dem Log Analytics Workspace und erzeugt ein einzelnes, interaktives HTML-Dashboard, das uns geschickt wird. **Hauptziel des Dashboards: False Positives erkennen und beheben**, also konkrete, umsetzbare Exclusions als Terraform liefern.

Vorbild ist das Beispiel-Dashboard aus dem Screenshot: Dark Theme, Übersichtskacheln, Aktivität über die Zeit, Top-Regeln, -IPs und -Hosts, Eventsuche und ein Request-Detail-Dialog mit Anomaly Score und den einzelnen Regel-Events.

## User stories
1. Als Kunde mit der Rolle Log Analytics Reader will ich ein Skript mit Workspace-ID und Zeitraum aufrufen und eine HTML-Datei erhalten, die ich weiterschicken kann, ohne dem Dienstleister Azure-Zugriff zu geben.
   - Fehler: Fehlt ein Az-Modul, sind keine Rechte vorhanden oder ist der Workspace unbekannt, bricht das Skript vorab mit einer deutschen, handlungsorientierten Meldung und einem Exit-Code ≠ 0 ab (z. B. `Install-Module Az.OperationalInsights`, „Rolle Log Analytics Reader fehlt“).
   - Leer: Gibt es im Zeitraum keine WAF-Logs, entsteht trotzdem ein Dashboard mit Leerzustand. Es weist darauf hin, die Diagnoseeinstellungen (Firewall-Log an den Workspace) zu prüfen.
   - Validierung: `-Last` und `-From`/`-To` schließen sich gegenseitig aus. `-From` muss vor `-To` liegen. Ungültige Werte führen zum Abbruch mit Meldung.
   - Performance: große Zeiträume werden automatisch in Zeitscheiben abgefragt (Limits: 500.000 Zeilen und 64 MB pro Abfrage).
2. Als WAF-Betreuer will ich im Dashboard auf einen Blick sehen, wie viele Requests blockiert, per Anomaly Score bewertet oder nur geloggt wurden und wie sich das über die Zeit verteilt, damit ich Ausmaß und Zeitpunkt eines Problems erkenne.
3. Als WAF-Betreuer will ich auf eine Regel, IP, einen Host, eine URI, ein Gateway oder eine Policy klicken und alle Ansichten danach filtern, damit ich mich von der Übersicht bis zum einzelnen Request durcharbeite.
   - Filter werden als Chips angezeigt und lassen sich einzeln entfernen. Auf der Zeitachse grenzt man den Zeitraum per Ziehen ein.
   - Der Filterzustand steht im URL-Hash. Eine geteilte Datei mit Hash öffnet dieselbe Ansicht.
   - Leer: Ergibt die Filterkombination keine Treffer, erscheint ein Leerzustand mit einem Button zum Zurücksetzen der Filter.
4. Als WAF-Betreuer will ich nach IP, URL, Host oder Text suchen und einen Request öffnen, um alle Regel-Events dieses Requests (über die Transaction-ID gruppiert) mit Anomaly Score, Mode, Policy, gematchten Variablen und Meldungen zu sehen.
5. Als WAF-Betreuer will ich eine Liste der False-Positive-Kandidaten (Regel + Match-Variable + Selector), sortiert nach einem nachvollziehbar begründeten FP-Score, damit ich nicht selbst Tausende Events auswerten muss.
6. Als WAF-Betreuer will ich für jeden Kandidaten einen Exclusion-Vorschlag als Terraform-Snippet. Mehrere ausgewählte Kandidaten sollen sich zu einem Block pro Policy zusammenfassen und kopieren lassen, damit ich die Lösung direkt in unser Terraform übernehmen kann.
   - Ist ein Treffer nicht exkludierbar, zeigt das Dashboard den Grund und Alternativen als Terraform (siehe Entscheidungen).
   - Die Auswahl bleibt im Browser (localStorage) erhalten, solange dieselbe Datei geöffnet wird.
7. Als Kunde will ich, dass sensible Werte (Session-IDs, Tokens, Passwörter) nicht vollständig im weitergegebenen HTML stehen, außer ich schalte das bewusst frei.

## Goals
- False Positives schnell finden und mit kopierfertigem Terraform beheben.
- Läuft beim Kunden mit minimalen Rechten (Log Analytics Reader) und Standardmitteln (Windows PowerShell 5.1 oder PowerShell 7 mit Az-Modulen).
- Ergebnis ist eine einzige HTML-Datei, die sich weitergeben lässt und im Desktop-Browser flüssig bedienbar ist.

## Non-goals
- Front Door WAF und andere WAF-Typen.
- Exclusions automatisch einspielen oder die WAF-Policy auslesen bzw. ändern (das Skript liest nur Log Analytics).
- Snippets in Azure PowerShell, CLI oder Bicep (nur Terraform).
- Mehrere Workspaces in einem Lauf.
- Mobile Geräte und Tablets.
- Mehrsprachigkeit (nur Deutsch).
- Dauerhaftes Monitoring, Alarmierung oder Zeitplanung (das Skript wird bei Bedarf manuell ausgeführt).

## Anti-goals
- Pauschale Empfehlungen, die den Schutz unnötig aufweichen (z. B. ganze Regelgruppen deaktivieren), obwohl eine enge Exclusion reicht. Vorschläge sind immer so eng wie möglich: konkreter Selector, auf die Regel-ID begrenzt.
- Ein Black-Box-Score: Jede FP-Bewertung zeigt, warum sie so ausfällt.
- Weitergabe vollständiger Secrets per Standardeinstellung.
- Das Skript ändert nichts in Azure.

## Platforms
- **Skript:** Windows PowerShell 5.1 und PowerShell 7.x. Kein 7-only-Syntax (`?:`, `??`, `ForEach-Object -Parallel`). Benötigt die Az-Module (`Az.Accounts`, `Az.OperationalInsights`). Läuft interaktiv beim Kunden.
- **Dashboard:** nur Desktop-Browser (Edge, Chrome, Firefox) ab ca. 1280 px Breite, als lokal geöffnete Datei (`file://`). Internetzugang beim Öffnen ist nötig, weil die Bibliotheken per CDN geladen werden.

## Technology
- **Datenzugriff:** `Connect-AzAccount` (interaktiv), `Invoke-AzOperationalInsightsQuery` mit KQL.
- **Quelltabellen:** `AzureDiagnostics` (Category `ApplicationGatewayFirewallLog`) und `AGWFirewallLogs`. Beide werden abgefragt und auf ein gemeinsames Event-Schema gebracht.
- **Ausgabe:** HTML aus einem Template. Die Daten werden als JSON eingebettet, JS und CSS stehen inline in der Datei.
- **Frontend:** Preact + htm per CDN (ohne Build), Apache ECharts per CDN für die Zeitachse (Zoom und Brush) und Diagramme. Keine UI-Komponentenbibliothek, sondern eigenes Dark-Theme-CSS im Stil des Screenshots.
- **Kein Backend, keine API:** Alle Berechnungen für Filter, Suche und Snippet-Zusammenführung laufen im Browser auf den eingebetteten Daten. Aggregate und FP-Kandidaten werden vom Skript vorberechnet.
- **Tests:** Pester (Normalisierung, Zeitscheiben, Heuristik, Maskierung, Terraform-Erzeugung, Fehlerpfade mit gemockter Az-Abfrage) mit realistischen Beispiel-Logs in beiden Tabellenformaten. Playwright-E2E auf dem erzeugten HTML im Desktop-Browser.
- **Lieferform:** Ordner bzw. ZIP mit Skript und Template-Dateien nebeneinander, ohne Build-Schritt.

## Constraints
- Log-Analytics-Limits pro Abfrage: 500.000 Zeilen und 64 MB.
- Gematchte Werte im Log können Secrets enthalten. Das HTML wird per Mail oder Chat weitergegeben.
- Die WAF-Policy selbst ist nicht lesbar. Regelsatztyp und -version (z. B. OWASP 3.2, Microsoft_DefaultRuleSet 2.1) kommen deshalb aus den Logfeldern.
- Exclusion-Möglichkeiten des Application Gateway WAF: Match-Variablen `RequestHeaderNames/Keys/Values`, `RequestCookieNames/Keys/Values`, `RequestArgNames/Keys/Values`; Operatoren `Equals`, `StartsWith`, `EndsWith`, `Contains`, `EqualsAny`; Einschränkung pro Regelsatz, Gruppe oder Regel.

## Approaches considered
- **Zugriff:** Az-Modul (gewählt: verbreitet, eine Rolle reicht) / Azure CLI / beides automatisch erkennen (mehr Code) / Offline-Export aus dem Portal (verworfen: für den Kunden umständlicher).
- **Tabelle:** beide automatisch (gewählt: funktioniert bei jedem Kunden, auch mitten in einer Umstellung) / nur Legacy / nur ressourcenspezifisch / per Parameter.
- **Datenmenge:** Zeitscheiben plus Event-Limit (gewählt) / alles roh einbetten (verworfen: HTML kann Hunderte MB groß werden) / nur Blocks (verworfen: Zusammenhang des Requests ginge verloren).
- **Frontend:** Preact+htm + ECharts (gewählt: Komponenten ohne Build, gut wartbar bei vielen Ansichten und Cross-Filter) / Alpine + Chart.js (wird bei Drill-down-Logik unübersichtlich) / Vanilla + SVG (viel Eigencode) / Vue 3 (größer, kein Mehrwert).
- **UI-Bibliothek:** eigenes CSS (gewählt) / Web Awesome / Pico CSS.
- **Offline:** CDN erlaubt (Entscheidung des Nutzers). Die Datei bleibt dadurch kleiner; zum Öffnen ist Internet nötig.
- **Drill-down:** globaler Cross-Filter (gewählt) / eigene Detailseiten / nur Modals.
- **Lieferform:** Ordner/ZIP (gewählt, kein Build) / eine gebündelte .ps1 / PowerShell-Modul.

## Decisions
1. **Nur Application Gateway WAF.**
2. **Beide Log-Tabellen automatisch:** Das Skript fragt `AzureDiagnostics` (Category `ApplicationGatewayFirewallLog`) und `AGWFirewallLogs` ab, normalisiert die Ergebnisse auf ein Event-Schema und entfernt doppelte Events, falls beide Tabellen dieselben Daten enthalten. Szenario: Ein Kunde stellt mitten im Zeitraum auf ressourcenspezifische Tabellen um, dann liegen die Daten in beiden Tabellen.
3. **Aufruf und Parameter:** `-WorkspaceId` (Pflicht), Zeitraum entweder `-Last` (z. B. `1h`, `24h`, `7d`, `30d`; Standard `24h`) oder `-From`/`-To`, optional `-GatewayName`, `-MaxEvents` (Standard 50.000), `-IncludeFullValues`, `-SampleData` (Demo ohne Azure) und ein Ausgabepfad.
4. **Datenumfang:** ein Workspace pro Lauf mit allen Gateways und Policies. Gefiltert wird im Dashboard (Gateway, Policy, Host).
5. **Zeitscheiben + Event-Limit:** Die Abfrage wird automatisch in Zeitscheiben aufgeteilt, damit kein Limit greift. Kacheln, Zeitachse, Top-Listen und FP-Kandidaten beruhen auf **allen** Events. Roh-Events für Suche und Drill-down werden bis `-MaxEvents` eingebettet. Ist das Limit erreicht, sagt das Dashboard deutlich, dass die Eventliste gekürzt ist. Szenario: 7 Tage mit 2 Mio. Events ergeben trotz Kappung korrekte Statistiken, die Eventliste ist als gekürzt markiert.
6. **Request-Korrelation:** Regel-Events werden über die Transaction-ID zu einem Request gruppiert. Der Anomaly Score kommt aus dem Blocking-Evaluation-Event (z. B. 949110, „Total Score: 8“).
7. **Datenschutz:** Gematchte Werte werden standardmäßig gekürzt (Richtwert 40 Zeichen). Werte zu Selektoren wie `password`, `token`, `secret`, `authorization` werden maskiert. `-IncludeFullValues` hebt beides auf. Client-IPs bleiben unverändert, weil die FP-Heuristik sie braucht.
8. **Fehlerverhalten:** Vorab-Checks (Module, Anmeldung, Workspace-Zugriff) brechen mit einer deutschen, handlungsorientierten Meldung und einem Exit-Code ≠ 0 ab. Leere Ergebnisse ergeben ein Dashboard mit Leerzustand und einem Hinweis auf die Diagnoseeinstellungen.
9. **Drill-down als globaler Cross-Filter:** Jeder Klick auf Regel, IP, Host, URI, Gateway, Policy oder Aktion setzt einen Filter-Chip, und alle Ansichten filtern mit. Auf der Zeitachse grenzt man per Brush den Zeitraum ein. Ein Klick auf ein Event öffnet den Request-Detail-Dialog. Der Zustand steht im URL-Hash. Im Dashboard lässt sich die Zeit zwischen UTC (Standard) und Lokalzeit umschalten.
10. **Ansichten** (in Anlehnung an den Screenshot): Kopf mit Zeitraum, Workspace und Datenstand. Filterleiste. Übersichtskacheln (Events gesamt, Blocked, Anomaly-scored, Logged/Matched, Client-IPs, ausgelöste Regeln). Aktivität über die Zeit nach Aktion. Top-Regeln, Top-Client-IPs, Top-Hosts und Top-URIs. **FP-Kandidaten mit Exclusion-Vorschlägen.** Eventsuche mit Tabelle. Request-Detail-Dialog.
11. **FP-Heuristik:** Ein Kandidat ist eine Gruppe aus Regel-ID + Match-Variable + Selector (je Policy). Der Score berücksichtigt mindestens: Anzahl verschiedener Client-IPs, Anzahl verschiedener URIs und Hosts, Gleichförmigkeit über die Zeit und Regelvielfalt pro beteiligter IP (viele verschiedene Regeln von einer IP sprechen für einen Angriff). Jeder Score zeigt die Faktoren, die ihn begründen. Die genaue Gewichtung legt die Spec fest. Szenario: 942100 auf `CookieValue:sessionId` bei 120 IPs → hoher FP-Score; eine IP mit 40 verschiedenen Regeln → niedriger FP-Score für ihre Treffer.
12. **Exclusion-Vorschläge nur als Terraform** (`azurerm_web_application_firewall_policy`, `managed_rules.exclusion` mit `excluded_rule_set` → `rule_group` → `excluded_rules`). Jeder Vorschlag ist so eng wie möglich: Selector `Equals` auf genau die betroffene Regel-ID. Regelsatztyp und -version kommen aus den Logs.
13. **Sammel-Snippet:** Per Checkbox ausgewählte Kandidaten werden pro Policy zu einem Terraform-Block zusammengeführt. Ein Button kopiert ihn. Die Auswahl wird in localStorage gespeichert (pro Datei bzw. Datenstand).
14. **Nicht exkludierbare Treffer:** Das Dashboard zeigt den Grund (z. B. Match auf `REQUEST_URI`, Body ohne benannten Parameter) und Alternativen als Terraform: `StartsWith`/`Contains`, wenn der Selector variiert (z. B. Cookies `sess_8f3a…`), die Regel per `rule_group_override` für die Policy deaktivieren oder eine Custom Rule bzw. Per-URI-Policy. Die Alternativen sind nach Eingriffstiefe sortiert, die engste zuerst.
15. **Sprache:** Oberfläche und Skriptmeldungen auf Deutsch. WAF-Fachbegriffe (Rule, Anomaly Score, Exclusion, Prevention/Detection) bleiben englisch.
16. **Frontend-Stack:** Preact + htm und ECharts per CDN mit festen Versionen, eigenes Dark-Theme-CSS ohne UI-Bibliothek. Die Daten werden als JSON-Block eingebettet.
17. **Lieferung als Ordner/ZIP:** Skript und Template-Dateien liegen nebeneinander, kein Build-Schritt.
18. **Tests:** Pester mit Fixtures für beide Tabellenformate und gemocktem `Invoke-AzOperationalInsightsQuery`, Playwright-E2E (nur Desktop) auf einem mit `-SampleData` erzeugten Dashboard.

## Glossary
- **Event:** eine Logzeile, also ein Regeltreffer zu einem Request.
- **Request:** alle Events mit derselben Transaction-ID.
- **Aktion (Action):** `Blocked`, `AnomalyScoring` bzw. `Matched`, `Detected`, `Allowed`/`Log` laut Log.
- **Anomaly Score:** Summe der Regelgewichte eines Requests. Bei Überschreitung (typisch ≥ 5) blockiert Regel 949110.
- **Match-Variable / Selector:** worauf eine Regel angeschlagen hat, z. B. `CookieValue` / `sessionId`.
- **FP-Kandidat:** Gruppe aus Regel-ID + Match-Variable + Selector je Policy, mit FP-Score.
- **FP-Score:** heuristische, begründete Wahrscheinlichkeit, dass ein Kandidat ein False Positive ist.
- **Exclusion:** WAF-Policy-Eintrag, der eine Match-Variable/einen Selector für bestimmte Regeln von der Prüfung ausnimmt.
- **Zeitscheibe:** Teilabfrage über einen Ausschnitt des Zeitraums, damit die Abfrage-Limits nicht greifen.
- **Filter-Chip:** sichtbarer, entfernbarer globaler Filter im Dashboard.

## Left to the builder
- Nichts ausdrücklich delegiert. Die genaue Gewichtung des FP-Scores und das Schema des Ausgabedateinamens legt die Spec fest.
