# 0002 – Dashboard: Zeitraum, Klick-Filter, Seiten und Blockgrund

- **Status:** Accepted
- **Date:** 2026-12-18
- **Design:** https://claude.ai/artifact/Er3kJ7Z9toioekUyUSfFLX#page-p0002 (freigegeben 2026-12-18); geänderte Artboards auf `#page-p0001`: `Main`, `RequestDetail`, `FpDetail`

## Intent
Das Dashboard aus 0001 soll im Alltag feiner auswertbar werden. Auslöser war Nutzerfeedback:
- Ein Zeitraum lässt sich bisher nur grob über die Zeitachse wählen.
- Die beiden Tabellen unten werden beliebig lang.
- Nur die Eventliste hat eine Textsuche.
- Nur die IP ist per Klick filterbar.
- Es ist nicht erkennbar, warum genau ein Request geblockt wurde.

Nutzen hat der WAF-Betreuer, der False Positives eingrenzt und Exclusions ableitet.

## User stories
1. Als WAF-Betreuer will ich einen Zeitraum minutengenau per Von/Bis eingeben, damit ich einen bekannten Vorfall gezielt untersuchen kann.
2. Als WAF-Betreuer will ich, dass die FP-Kandidaten auf den Zeitraum reagieren. So sehe ich nur Kandidaten, die in dem Zeitraum aufgetreten sind.
3. Als WAF-Betreuer will ich in der Eventliste per Klick auf Aktion, Regel, IP, Host, URI oder Meldung filtern, damit ich ohne Tippen eingrenzen kann.
4. Als WAF-Betreuer will ich die FP-Kandidaten per Freitext durchsuchen, damit ich einen bestimmten Parameter, Pfad oder eine bestimmte IP schnell finde.
5. Als WAF-Betreuer will ich in beiden Tabellen 20/50/100/500 Zeilen pro Seite wählen und blättern. So bleibt die Seite überschaubar und ich komme trotzdem an alle Treffer.
6. Als WAF-Betreuer will ich bei einem Request bzw. Event sehen, welche Regel blockiert hat und welche Regeln den Score ausgelöst haben, damit ich weiß, wo eine Exclusion ansetzen muss.

## Goals
- Minutengenauer Zeitraum für Events und Requests.
- Gleiche Klick-Filter-Bedienung für alle sichtbaren Felder der Eventliste.
- Suche und Paginierung in beiden Tabellen.
- Der Blockgrund ist ohne WAF-Vorwissen ablesbar.

## Non-goals
- Minutengenaue Kacheln, Zeitachse und Top-Listen (sie bleiben im Raster des Skripts).
- Neuberechnung von Score und Kennzahlen der FP-Kandidaten für einen Teilzeitraum.
- Filter auf den exakten Meldungstext.
- Seite und Seitengröße im URL-Hash.
- Alles, was in 0001 als „Nicht im Umfang“ steht (Front Door, Schreiben in Azure, Mobile, Offline-HTML usw.).

## Anti-goals
- Die HTML-Datei soll nicht spürbar wachsen. Das Faktenraster wird nicht verfeinert.
- Kacheln und Listen dürfen keine widersprüchlichen Zahlen zeigen, ohne dass ein Hinweis den Grund nennt.

## Platforms
Unverändert wie 0001: nur Desktop-Chromium, Dark Theme. Test-Geräte `desktop` 1440×900, Randgeräte `narrow` 1280×800 und `wide` 1920×1080.

## Technology
Unverändert wie 0001:
- PowerShell 5.1/7 erzeugt das Modell und das HTML.
- Frontend mit Preact + htm, ECharts per CDN, eigenes Dark-Theme-CSS ohne UI-Bibliothek.
- Tests mit Pester 5, `node --test`, Playwright und Biome.
- Kein Backend, keine API. Alle Daten sind als JSON im HTML eingebettet.

Änderungen betreffen:
- **Skript/Modell:** zusätzliche Felder pro Kandidat (siehe Entscheidungen 2 und 4), KQL-Abfrage der Kandidaten.
- **Frontend:** Filterleiste, Eventliste, FP-Tabelle, Request-Dialog, FP-Dialog, Filterlogik (`filter.js`, `search.js`), neue Paginierungskomponente.

## Constraints
- Die Fakten bleiben im bestehenden Raster: 5 min bei Zeiträumen ≤ 1 Tag, 1 h bei ≤ 7 Tagen, sonst 6 h.
- Die Eventliste kann gekürzt sein (`-MaxEvents`). Auslöser-Angaben beruhen auf den eingebetteten Events.
- Die Schwelle des Anomaly Scorings steht nicht in den Logs.

## Approaches considered
- **Minutengenauer Zeitraum**
  - Gewählt: Von/Bis-Felder. Events filtern minutengenau, die übrigen Ansichten gerundet und mit Hinweis. Kein Datenwachstum.
  - Verworfen: Fakten immer im 1-Minuten-Raster. Datei und Abfragedauer wachsen stark (7 Tage = 10.080 Zeitscheiben pro Kombination).
  - Verworfen: Zoom per Neuberechnung aus Events. Ungenau bei gekürzter Eventliste.
- **FP-Kandidaten und Zeit**
  - Gewählt: Zeitscheiben pro Kandidat einbetten und nur Kandidaten mit Treffern zeigen.
  - Verworfen: Zeitfilter weiter ignorieren.
  - Verworfen: Score im Browser neu berechnen. Ungenau und aufwendig.
- **Meldung klicken**
  - Gewählt: setzt den Regel-Chip, weil die Meldung praktisch der Regeltext ist.
  - Verworfen: eigener Meldungsfilter. Er würde nur auf Events wirken, Kacheln und Liste liefen dann auseinander.
  - Verworfen: Klick trägt den Text ins Suchfeld ein.
- **FP-Suche**
  - Gewählt: eigenes Suchfeld an der Tabelle.
  - Verworfen: gemeinsames Feld für beide Tabellen.
  - Verworfen: Suche als Chip.
- **Blockgrund**
  - Gewählt: Box im Request-Dialog, Zeile „Auslöser“ in der Eventliste, Hinweis im FP-Dialog.
  - Verworfen: nur Request-Dialog.
  - Verworfen: nur Erklärtext.

## Decisions
1. **Zeitraum per Von/Bis.**
   - Die Filterleiste bekommt zwei Felder Von/Bis mit Datum und Uhrzeit auf die Minute, in der eingestellten Zeitzone (UTC/lokal).
   - Ziehen auf der Zeitachse füllt dieselben Felder. Der Zeitraum erscheint wie bisher als Chip und lässt sich dort entfernen.
   - Eventliste und Request-Dialog filtern minutengenau (`[Von, Bis)`).
   - Kacheln, Zeitachse und Top-Listen runden auf das Raster der Fakten. Ein Hinweis nennt den gerundeten Bereich, sobald die Eingabe nicht auf dem Raster liegt.
   - Ungültige Eingaben (Von ≥ Bis, ganz außerhalb des Datenzeitraums) werden abgelehnt, mit Meldung am Feld.
   - *Szenario:* Bei 7 Tagen Daten (Raster 1 h) und Eingabe 14:07–14:23 zeigt die Eventliste exakt diese 16 Minuten. Die Kacheln zeigen 14:00–15:00 mit Hinweis.
2. **FP-Kandidaten reagieren auf den Zeitraum.**
   - Das Skript bettet pro Kandidat die Zeitscheiben (im Fakten-Raster) ein, in denen er vorkommt.
   - Bei gesetztem Zeitraum erscheinen nur Kandidaten mit mindestens einer Zeitscheibe darin. Dafür wird der Zeitraum auf das Raster gerundet.
   - Score und Kennzahlen bleiben auf den Gesamtzeitraum bezogen. Der Hinweis „Kennzahlen beziehen sich auf den gesamten Zeitraum.“ bleibt.
3. **Klick-Filter in der Eventliste.**
   - Aktion, Regel, Client-IP, Host, URI und Meldung sind Buttons und setzen einen Chip, wie heute die IP.
   - URI setzt den Pfad ohne Query, wie die bestehende Dimension `uri`.
   - Meldung setzt den Chip für die Regel des Events.
   - Ein Klick auf eine Zelle öffnet nicht den Request-Dialog. Ein Klick auf den Rest der Zeile öffnet ihn weiterhin.
   - Im Request-Dialog werden Host und URI klickbar wie die IP: Filter setzen, Dialog schließen.
4. **FP-Kandidaten reagieren auf Host-, URI- und Aktion-Chips.**
   - Das Skript bettet pro Kandidat die Hosts und URI-Pfade ein, mit derselben Obergrenze wie die IP-Liste.
   - Aktion-Chip „Blocked“: Kandidaten mit `blockedRequests > 0`.
   - Aktion-Chips „Matched“ und „Detected“: Kandidaten mit `requests > blockedRequests`.
5. **Suche bei den FP-Kandidaten.**
   - Eigenes Suchfeld über der Tabelle, bedient wie bei den Events (Absenden per Enter oder Button). Die beiden Suchen sind unabhängig.
   - Die Suche unterscheidet nicht zwischen Groß- und Kleinschreibung.
   - Durchsucht werden Regel, Gruppe, MatchVar, Selector, Policy, Beispielwerte, Beispiel-URIs, Hosts und IPs.
   - Die Suche wirkt zusätzlich zu den Filtern.
6. **Paginierung in beiden Tabellen.**
   - Seitengrößen 20/50/100/500, Standard 20. Die Wahl wird pro Tabelle in localStorage gespeichert.
   - Jede Änderung an Filter, Zeitraum oder Suche setzt die Tabelle auf Seite 1.
   - Unter der Tabelle stehen „Zeige 21–40 von 1.234“ und Erste/Zurück/Weiter/Letzte. Nicht mögliche Buttons sind deaktiviert.
   - Die bisherige Grenze von 200 Zeilen in der Eventliste und ihr Hinweis entfallen.
7. **„Warum blockiert?“ im Request-Dialog.**
   - Bei einem blockierten Request zeigt eine Box oben die blockierende Regel, z. B. 949110 mit dem Score. Dazu die Schwelle als „typischerweise 5“, weil sie nicht in den Logs steht.
   - Darunter die Auslöser: alle Regel-Events desselben Requests mit Aktion Matched bzw. Detected und gematchter Variable, z. B. „942100 SQLI auf ARGS:q“.
   - Die Auslöser-Zeilen in der Tabelle sind markiert.
   - Blockt eine Regel direkt, ohne Anomaly Scoring, nennt die Box nur diese Regel.
   - Ist die Eventliste gekürzt, steht in der Box der Hinweis, dass Auslöser fehlen können.
8. **Auslöser in der Eventliste.**
   - Bei Blocked-Events einer Auswertungsregel steht unter der Meldung klein „Auslöser: 942100, 920230“.
   - Die Regel-IDs stammen aus den eingebetteten Events desselben Requests. Jede ID ist klickbar und setzt den Regel-Filter.
   - Keine neue Spalte.
9. **FP-Dialog:** Die Zeile „Beteiligt an X blockierten Requests“ zeigt `blockedRequests`.

## Glossary
- **Auswertungsregel:** die Regel, die im Anomaly Scoring den Gesamtscore prüft und blockt (z. B. 949110 „Inbound Anomaly Score Exceeded“).
- **Auslöser:** Regel-Events eines Requests mit Aktion Matched oder Detected, die zum Anomaly Score beitragen.
- **Raster:** Zeitscheibenbreite der Fakten (`meta.stepMinutes`).
- **Zeitraum:** der Filter `[Von, Bis)` in Minuten.

## Left to the builder
- Die Obergrenze der Host- und URI-Listen pro Kandidat. Sie orientiert sich an der IP-Liste.
- Das genaue Format der eingebetteten Zeitscheiben pro Kandidat. Kompakt ist Pflicht, z. B. als Liste von Bucket-Indizes.
