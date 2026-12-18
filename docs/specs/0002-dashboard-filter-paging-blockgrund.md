# 0002 – Spec: Dashboard – Zeitraum, Klick-Filter, Seiten und Blockgrund

- **Status:** In Progress · **Datum:** 2026-12-18
- **Quelle:** [Plan 0002](../plans/0002-dashboard-filter-paging-blockgrund.md) · **Fortschritt:** [tasks.json](0002-dashboard-filter-paging-blockgrund.tasks.json)
- **Größe:** klein (1 Treffer: 5 Aufgaben) → eine Session
- **Umsetzung:** Skill `stefan:implement`, Branch `feature/0002-dashboard-filter-paging-blockgrund`
- **Vorab vom Nutzer:** keine

## 1. Umfang
Das Dashboard aus 0001 bekommt:
- einen minutengenauen Zeitraum (Von/Bis),
- Klick-Filter auf alle Felder der Eventliste,
- Suche und Seiten in beiden Tabellen,
- eine Erklärung, warum ein Request geblockt wurde.

Die FP-Kandidaten reagieren zusätzlich auf Zeitraum, Host, URI und Aktion.

**Nicht im Umfang:**
- minutengenaue Kacheln, Zeitachse und Top-Listen,
- Neuberechnung von Score und Kennzahlen der Kandidaten für einen Teilzeitraum,
- Filter auf den Meldungstext,
- Seite und Seitengröße in der URL,
- alles, was 0001 ausschließt.

**Bewusst akzeptierte Risiken:** wie 0001. Zusätzlich gilt: Hosts und URI-Pfade je Kandidat stehen im HTML.

## 2. Stack, Plattformen, Struktur
- Unverändert wie 0001 (siehe `CLAUDE.md`). Keine neue Abhängigkeit.
- Native `<input type="datetime-local">` mit `color-scheme: dark`, weil das Projekt keine UI-Bibliothek hat.
- **Test-Geräte:** `desktop` 1440×900, Randgeräte `narrow` 1280×800 und `wide` 1920×1080.
- Neue Dateien:
  - `src/template/app/paging.js` (reine Funktion),
  - `src/template/app/Pager.js` (Komponente),
  - `src/template/app/blockReason.js` (reine Funktion),
  - Tests in `tests/js/` bzw. `tests/e2e/` nach bestehendem Muster.

Befehle wie in `CLAUDE.md`: Prüfen `pwsh -NoProfile -File tools/Invoke-Check.ps1 [-Files <pfade>] [-E2E desktop|all]`, E2E einzeln `npx playwright test <datei> --project=desktop --reporter=line`, JS-Unit `node --test tests/js/<datei>`.

## 3. Datenmodell (Änderung an `candidates[]`)
Neue Felder je Kandidat:
- `buckets`: aufsteigende Ganzzahlen. Jede ist ein Bucket-Index, gezählt ab `floor(meta.from in Epoch-Minuten / stepMinutes) * stepMinutes`. Der Bucket beginnt bei `origin + index * stepMinutes`. Er enthält die Zeitscheiben, in denen der Kandidat Events hat.
- `hostList`: Hosts, höchstens 1000.
- `uriList`: URI-Pfade, höchstens 1000.

KQL `Candidates.kql`: zusätzlich `Buckets=make_set(bin(TimeGenerated, {{STEP}}), 10000), HostList=make_set(Host, 1000), UriList=make_set(UriPath, 1000)`. `Get-WafLogData` übergibt `STEP` auch an die Kandidaten-Abfrage. `ConvertTo-WafDashboardModel` bzw. `ConvertTo-WafCandidate` wandeln `Buckets` in Indizes um.

## 5. Anforderungen
**Modell**
- **REQ-01** Jeder Kandidat im Modell hat `buckets`, `hostList` und `uriList` (Abschnitt 3). Das gilt auch für `-SampleData`, und die Demo-Daten liefern dafür Werte. Ein Kandidat ohne Werte hat leere Listen. Indizes außerhalb des Bereichs kommen nicht vor.

**Filterlogik**
- **REQ-02** Zeitraum `{from, to}` (Epoch-Minuten, `[from, to)`):
  - Eventliste, Request-Dialog und Auslöser verwenden ihn minutengenau.
  - Kacheln, Zeitachse und Top-Listen verwenden ihn auf das Raster gerundet: `from` abgerundet, `to` aufgerundet auf ein Vielfaches von `stepMinutes`. Ein Bucket zählt, wenn sein Beginn im gerundeten Zeitraum liegt.
  - Die Rundung steht an genau einer Stelle (`roundTime` in `filter.js`).
- **REQ-03** FP-Kandidaten:
  - Bei gesetztem Zeitraum erscheint ein Kandidat nur, wenn mindestens ein Bucket-Beginn im gerundeten Zeitraum liegt.
  - Host- und URI-Chips greifen über `hostList` bzw. `uriList`.
  - Aktion-Chips: `Blocked` trifft Kandidaten mit `blockedRequests > 0`. `Matched` und `Detected` treffen Kandidaten mit `requests > blockedRequests`. Andere Aktionen treffen keinen Kandidaten.
  - Mehrere Werte einer Dimension sind mit ODER verknüpft, Dimensionen mit UND.
  - Ein Kandidat ohne `buckets`, `hostList` oder `uriList` (alte Datei) wird bei diesem Filter nicht ausgeblendet.
- **REQ-04** Klick-Filter in der Eventliste:
  - Aktion (Badge), Regel, Client-IP, Host, URI und Meldung sind Buttons. Ein Klick setzt den Chip der jeweiligen Dimension. Die URI setzt den Pfad ohne Query (Dimension `uri`), die Meldung setzt `rule` mit der Regel des Events.
  - Ein Klick auf einen solchen Button öffnet nicht den Request-Dialog. Ein Klick auf den Rest der Zeile öffnet ihn weiterhin.
  - Die Buttons sind nur so breit wie ihr Text.
  - Accessible Name ist der angezeigte Wert, bei der Aktion „Filter Aktion <Wert>“.
- **REQ-05** Im Request-Dialog sind Host und URI Buttons wie die IP. Ein Klick setzt den Filter (`host` bzw. `uri` = Pfad) und schließt den Dialog.

**Zeitraum**
- **REQ-06** Die Filterleiste hat die Felder „Von“ und „Bis“ (`datetime-local`, Minuten) in der eingestellten Zeitzone (UTC bzw. lokal):
  - Ohne Zeitraum sind die Felder leer. Mit Zeitraum zeigen sie ihn, auch nach Ziehen auf der Zeitachse.
  - Eine Änderung (`change`) übernimmt den Zeitraum, wenn er gültig ist.
  - Ein leeres Von bedeutet Datenbeginn, ein leeres Bis Datenende. Sind beide leer, wird der Zeitraum entfernt.
  - Der Chip „Zeit …“ und „Alle zurücksetzen“ funktionieren wie bisher.
- **REQ-07** Ungültige Eingaben werden nicht übernommen, der bisherige Zeitraum bleibt:
  - Von ≥ Bis: Meldung am Bis-Feld „Bis muss nach Von liegen.“
  - Keine Überschneidung mit dem Datenzeitraum: „Zeitraum liegt außerhalb der Daten (<meta.from> – <meta.to>).“ im Format `dd.MM.yyyy HH:mm`.
  - Das betroffene Feld bekommt `aria-invalid="true"`, die Meldung `role="alert"`.
- **REQ-08** Liegt der Zeitraum nicht auf dem Raster, erscheint unter der Filterleiste „Kacheln, Zeitachse und Top-Listen gerundet auf <HH:mm>–<HH:mm> (Raster <N min|N h>). Events minutengenau.“ Bei unterschiedlichen Tagen steht vor der Uhrzeit das Datum `dd.MM.`.

**Suche und Seiten**
- **REQ-09** Die FP-Kandidaten haben ein eigenes Suchfeld (Label „Kandidaten durchsuchen“, Button „Suchen“, Absenden per Enter):
  - Die Suche unterscheidet nicht zwischen Groß- und Kleinschreibung und wirkt zusätzlich zu den Filtern.
  - Durchsucht werden `ruleId`, `ruleGroup`, `matchVar`, `selectorKey`, `policy`, `sampleValues`, `sampleUris`, `hostList` und `ipList`.
  - Ohne Treffer erscheint „Keine FP-Kandidaten für diese Filter“.
  - Die Auswahl für den Terraform-Block bleibt von der Suche unberührt.
- **REQ-10** Beide Tabellen haben unter sich eine Seitenleiste:
  - „Zeilen pro Seite“ mit 20/50/100/500, Standard 20, gespeichert in `localStorage` (`waf.pageSize.candidates` bzw. `waf.pageSize.events`).
  - „Zeige <a>–<b> von <n>“ und „Seite <p> von <q>“.
  - Buttons „Erste Seite“, „Vorherige Seite“, „Nächste Seite“, „Letzte Seite“ (Icons mit `aria-label`). Nicht mögliche Buttons sind deaktiviert.
  - Bei 0 Treffern wird die Leiste nicht angezeigt.
  - Ein ungültiger gespeicherter Wert wird zu 20.
- **REQ-11** Paging-Verhalten:
  - Jede Änderung an Filtern, Zeitraum oder Suche der Tabelle setzt sie auf Seite 1. Ein Wechsel der Seitengröße auch.
  - Die Grenze von 200 Zeilen in der Eventliste und ihr Hinweis entfallen.
  - Die Trefferzahl („<n> Events“) bleibt sichtbar.

**Blockgrund**
- **REQ-12** Der Blockgrund eines Requests wird aus seinen eingebetteten Events ermittelt (`blockReason` in `blockReason.js`):
  - Die blockierende Regel ist das Event mit Aktion `Blocked`.
  - Hat dieses Event einen Score, handelt es sich um Anomaly Scoring. Auslöser sind dann alle anderen Events desselben Requests mit Aktion `Matched` oder `Detected`, in Reihenfolge der Events.
  - Ohne Score blockt die Regel direkt, es gibt keine Auslöser.
  - Ohne Blocked-Event gibt es keinen Blockgrund.
- **REQ-13** Im Request-Dialog erscheint bei Blockgrund eine Box „Warum blockiert?“:
  - Anomaly Scoring: „Regel <id> (Auswertung) hat geblockt: Anomaly Score <s> ≥ Schwelle (typischerweise 5). Ausgelöst durch:“. Darunter je Auslöser Regel, Gruppe und gematchte Variable `MatchVar:Selector`. Zum Schluss „Damit der Request durchgeht, muss der Score unter die Schwelle fallen, meist durch Exclusions für die Auslöser.“
  - Direkt: „Regel <id> <Gruppe> hat den Request direkt geblockt.“ und die gematchte Variable.
  - Bei `meta.truncated` steht zusätzlich „Eventliste gekürzt: Auslöser können fehlen.“
  - Auslöser-Zeilen der Tabelle sind markiert und tragen unter dem Aktion-Badge den Text „Auslöser“.
  - Der bisherige Hinweistext zur Schwelle entfällt.
- **REQ-14** In der Eventliste steht bei Blocked-Events mit Auslösern unter der Meldung „Auslöser: <id>, <id>“. Jede ID ist ein Button und setzt den Regel-Filter, ohne den Dialog zu öffnen.
- **REQ-15** Im FP-Dialog steht, wenn `blockedRequests > 0` ist, ein Badge „Beteiligt an <n> blockierten Requests“. Der Text „davon … blockiert“ entfällt.

## 6. UI
- **Design:** https://claude.ai/artifact/Er3kJ7Z9toioekUyUSfFLX#page-p0002 (Fehlerzustand `project/TimeRangeError.dc.html`). Geänderte Artboards auf `#page-p0001`: `project/Main.dc.html`, `project/RequestDetail.dc.html`, `project/FpDetail.dc.html`.
- **Stil:** bestehendes Dark-Theme-CSS in `src/template/styles/`.
  - Klickbare Werte: wie `.link-button`, aber in Textfarbe, gepunktet unterstrichen `#5a6a99`, Hover `#c3d4ff`.
  - Seitenleiste: Buttons `#1c2541` mit Border `#26314f`, deaktiviert transparent mit `#5a6584`.
  - Box „Warum blockiert?“: `#2a1216` mit Border `#6b2a30`, Überschrift `#ffd0d3`, Text `#f3dfe1`. Auslöser-Zeilen mit roter Innenkante links 3 px `#e5484d`, Label „Auslöser“ `#ffb3b6` 11 px.
  - Ungültiges Feld: Border `#e5484d`, Meldung `#ffb3b6` 12 px.
  - Badge FP-Dialog: wie die Box.
- **Abweichungen vom Mockup:**
  - Die Zeile der Eventliste bleibt als Ganzes klickbar. Der Zeit-Link im Mockup steht nur für den Zugang zum Request.
  - Aktionsnamen wie im Code (`Matched`/`Detected`), nicht `AnomalyScoring`/`Log`.

## 7. Builder-Entscheidungen
| Thema | Entscheidung | Grund |
|---|---|---|
| Format `buckets` | Index ab gerundetem `meta.from` statt Epoch-Minuten | kleinere Zahlen, Datei bleibt klein |
| Obergrenze Host/URI | 1000 wie `ipList` | gleiche Regel wie bestehend |
| Auswertungsregel erkennen | Blocked-Event mit `score != null` | `score` kommt aus „Total Score“ der Meldung (`WafEvents.kql`). Keine feste Regel-ID, da Regelsätze abweichen. |
| Auslöser in Eventliste | Index `tx → events` einmal beim Laden des Modells | sonst je Zeile ein Durchlauf über alle Events |
| Seite zurücksetzen | Tabellen-Seite als State, zurückgesetzt bei geänderter Signatur aus Filtern, Zeitraum und Suche | Seite ist echter Zustand. Die Signatur ist abgeleitet. |

## 8. Tests
**Seams:** reine Funktionen in `filter.js`, `search.js`, `paging.js` und `blockReason.js` (node --test), die PowerShell-Funktionen (Pester) und das Dashboard im Browser (Playwright gegen `.e2e/`-HTMLs aus `globalSetup`, Sample-Daten).

Testdaten: Sample-Daten bzw. feste Modelle im Test, `localStorage` je E2E-Test frisch.

Anzupassen:
- `tests/js/search.test.js` („250 hits yield 200 rows“): entfällt bzw. wird zu einem Paging-Test.
- `tests/js/filter.test.js` („matchCandidate … ignores other dimensions“): Host wirkt jetzt.
- Fixture `tests/fixtures/query-candidates.json` und Pester-Erwartungen zu Kandidatenfeldern.

## 9. Aufgaben

### T01 – Modell: Zeitscheiben, Hosts und URIs je Kandidat
**Ziel:** Das Modell enthält `buckets`, `hostList` und `uriList` je Kandidat (REQ-01).
**Dateien:** `src/kql/Candidates.kql`, `src/ps/Get-WafLogData.ps1`, `src/ps/ConvertTo-WafCandidate.ps1`, `src/ps/ConvertTo-WafDashboardModel.ps1`, `src/ps/New-WafSampleData.ps1`, `tests/fixtures/query-candidates.json`, zugehörige Pester-Tests.
**Testfälle:**
- [ ] Pester: Angenommen eine Kandidatenzeile mit `Buckets` 08:00 und 09:00, `From` 07:30 und Step 60. Dann sind `buckets` = `[1, 2]` (Ursprung 07:00), und `hostList` und `uriList` sind übernommen.
- [ ] Pester: Eine Zeile ohne die Spalten ergibt leere Listen.
- [ ] Pester: Die Kandidaten-Abfrage erhält den Step, d. h. der KQL-Text enthält `bin(TimeGenerated, 5m)` bei 1 Tag.
- [ ] Pester: `-SampleData` liefert für jeden Kandidaten mindestens einen Bucket, einen Host und eine URI.

### T02 – Filterlogik und Klick-Filter
**Ziel:** Die Filter wirken wie in REQ-02 bis REQ-05 beschrieben. **Abhängig:** T01.
**Dateien:** `src/template/app/filter.js`, `src/template/app/EventSearch.js`, `src/template/app/RequestDetail.js`, `src/template/app/FpCandidates.js` (nur Aufruf von `matchCandidate` mit Zeitraum und Modell-Meta), CSS, `tests/js/filter.test.js`, `tests/e2e/events.spec.js`.
**Testfälle:**
- [ ] Unit: `roundTime({from: 487, to: 683}, 5)` = `{from: 485, to: 685}`. Ein Bucket bei 480 zählt nicht, Buckets bei 485 und 680 zählen (`aggregate`).
- [ ] Unit: `matchCandidate` mit Zeitraum: Kandidat mit Bucket in der Spanne wird angezeigt, ohne Bucket darin nicht. Host, URI und Aktion (`Blocked` bzw. `Matched` gemäß REQ-03) wirken wie beschrieben. Fehlende Listen blenden nicht aus.
- [ ] E2E (desktop): In der Eventliste setzt ein Klick auf den Host den Chip „Host …“, ohne dass sich ein Dialog öffnet. Ebenso die Meldung, die den Chip „Regel <id>“ setzt.
- [ ] E2E (desktop): Ein Klick rechts neben dem Meldungstext öffnet weiterhin den Request (bestehender Test bleibt grün). Im Dialog setzt ein Klick auf den Host den Filter und schließt den Dialog.

### T03 – Zeitraum per Von/Bis
**Ziel:** REQ-06 bis REQ-08. **Abhängig:** T02.
**Dateien:** `src/template/app/FilterBar.js`, ggf. `src/template/app/format.js`, CSS, neue `tests/e2e/time-range.spec.js`, Unit-Tests für Parse-/Validierungsfunktionen.
**Testfälle:**
- [ ] Unit: Validierung meldet Von ≥ Bis und „außerhalb der Daten“ mit den Texten aus REQ-07. Gültige Eingaben ergeben Epoch-Minuten in UTC bzw. lokal.
- [ ] Unit: Der Hinweistext aus REQ-08 lautet bei Step 5 und 08:07–11:23 „…gerundet auf 08:05–11:25 (Raster 5 min)…“. Bei Step 60 steht „Raster 1 h“. Bei einem Zeitraum auf dem Raster gibt es keinen Hinweis.
- [ ] E2E (desktop): Von/Bis eintippen → Chip „Zeit …“ erscheint, die Eventliste enthält nur Events im Zeitraum, der Hinweis ist sichtbar. Ziehen auf der Zeitachse füllt die Felder.
- [ ] E2E (desktop): Bis vor Von → Meldung „Bis muss nach Von liegen.“ erscheint, der bisherige Chip bleibt.
- [ ] Visuell (desktop, narrow): Die Filterleiste mit Feldern bricht sauber um und entspricht dem Artboard `Main` bzw. `TimeRangeError`.

### T04 – Seiten und FP-Suche
**Ziel:** REQ-09 bis REQ-11. **Abhängig:** T02.
**Dateien:** neu `src/template/app/paging.js`, `src/template/app/Pager.js`. Zu ändern: `src/template/app/search.js`, `src/template/app/EventSearch.js`, `src/template/app/FpCandidates.js`, CSS, `tests/js/search.test.js`, neu `tests/js/paging.test.js`, `tests/e2e/candidates.spec.js`, `tests/e2e/events.spec.js`.
**Testfälle:**
- [ ] Unit: `paginate` mit 46 Zeilen, Größe 20, Seite 3 ergibt Zeilen 41–46, `pages` 3. Seite 9 wird auf 3 begrenzt. 0 Zeilen ergeben 0 Seiten.
- [ ] Unit: `searchEvents` liefert alle Treffer (keine 200er-Grenze). `searchCandidates` findet über `hostList`, `sampleValues` und `ipList`, ohne Unterscheidung der Groß- und Kleinschreibung.
- [ ] E2E (desktop): Die Eventliste zeigt 20 Zeilen und „Zeige 1–20 von <n>“. Mit „Nächste Seite“ erscheint 21–40. „Zeilen pro Seite“ 50 bleibt nach dem Neuladen erhalten, und ein Filterklick springt auf Seite 1.
- [ ] E2E (desktop): Die FP-Suche nach einem Selector der Sample-Daten zeigt nur passende Kandidaten. Ohne Treffer erscheint „Keine FP-Kandidaten für diese Filter“.

### T05 – Blockgrund
**Ziel:** REQ-12 bis REQ-15. **Abhängig:** T02, T04.
**Dateien:** neu `src/template/app/blockReason.js`. Zu ändern: `src/template/app/model.js` (Index `tx → events`), `src/template/app/RequestDetail.js`, `src/template/app/EventSearch.js`, `src/template/app/FpDialog.js`, CSS, neu `tests/js/blockReason.test.js`, `tests/e2e/events.spec.js`, `tests/e2e/candidates.spec.js`.
**Testfälle:**
- [ ] Unit: `blockReason`
  - Request mit 949110 Blocked (Score 8), 942100 Matched, 920230 Matched und 942200 Detected: Auslöser sind diese drei in Reihenfolge.
  - Blocked ohne Score: direkt, keine Auslöser.
  - Kein Blocked: null.
- [ ] E2E (desktop): Ein blockierter Request zeigt die Box „Warum blockiert?“ mit Score und den Auslöser-IDs. Die Auslöser-Zeilen tragen „Auslöser“.
- [ ] E2E (desktop): In der Eventliste steht bei einem Blocked-Event „Auslöser: …“. Ein Klick auf eine ID setzt den Regel-Chip, ohne Dialog.
- [ ] E2E (desktop): Der FP-Dialog eines Kandidaten mit blockierten Requests zeigt „Beteiligt an <n> blockierten Requests“.
- [ ] Visuell (desktop): Request-Dialog und FP-Dialog entsprechen den Artboards `RequestDetail` und `FpDetail`.

## 10. Offene Punkte
keine
