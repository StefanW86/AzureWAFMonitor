# AzureWAFMonitor

## Zweck

`Export-WafDashboard.ps1` liest die Application-Gateway-WAF-Logs aus einem Log-Analytics-Workspace und erzeugt daraus eine eigenständige HTML-Datei: Dashboard mit Cross-Filter, Kandidaten für Falschmeldungen (False Positives) und fertigen Terraform-Exclusions. Das Skript liest nur und schreibt nichts nach Azure.

## Voraussetzungen

- PowerShell 5.1 oder 7.x
- Module: `Install-Module Az.Accounts, Az.OperationalInsights -Scope CurrentUser`
- Rolle „Log Analytics Reader“ auf dem Workspace
- Internet beim Öffnen des HTML (Bibliotheken von cdn.jsdelivr.net)
- Windows PowerShell 5.1: Nach dem Entpacken `Unblock-File -Path .\Export-WafDashboard.ps1` ausführen, bzw. das Skript einmalig mit `powershell.exe -ExecutionPolicy Bypass -File .\Export-WafDashboard.ps1 ...` starten, falls die Ausführungsrichtlinie es blockiert.

## Workspace-ID finden

Azure-Portal → Log Analytics Workspace → Übersicht → Workspace-ID.

## Aufrufbeispiele

```powershell
# Standard: letzte 24 Stunden
./Export-WafDashboard.ps1 -WorkspaceId 00000000-0000-0000-0000-000000000000

# Letzte 7 Tage (1h bis 90d)
./Export-WafDashboard.ps1 -WorkspaceId <id> -Last 7d

# Absoluter Zeitraum; ohne Offset gilt die Lokalzeit
./Export-WafDashboard.ps1 -WorkspaceId <id> -From '2025-01-10 08:00' -To '2025-01-10 18:00'

# Nur bestimmte Application Gateways
./Export-WafDashboard.ps1 -WorkspaceId <id> -GatewayName agw-prod, agw-test

# Höchstens 10000 Ereignisse einbetten (1 bis 500000, Standard 50000)
./Export-WafDashboard.ps1 -WorkspaceId <id> -MaxEvents 10000

# Matched Values ungekürzt und unmaskiert (siehe Datenschutz)
./Export-WafDashboard.ps1 -WorkspaceId <id> -IncludeFullValues

# Zieldatei festlegen
./Export-WafDashboard.ps1 -WorkspaceId <id> -OutputPath ./out/waf.html

# Ohne Azure-Zugang mit Beispieldaten ausprobieren
./Export-WafDashboard.ps1 -SampleData -OutputPath ./out/demo.html
```

## Datenschutz

- Das HTML enthält Client-IPs, Hosts und URIs. Datei entsprechend schützen und nicht unkontrolliert weitergeben.
- Matched Values sind gekürzt, Werte von `password`, `token`, `secret`, `authorization` oder `apikey` sind maskiert.
- `-IncludeFullValues` hebt Kürzung und Maskierung auf; nur bewusst verwenden.

## Fehlermeldungen und Abhilfe

| Meldung | Abhilfe |
|---|---|
| `PowerShell-Modul <Name> (ab Version 3.0) fehlt.` | `Install-Module <Name> -Scope CurrentUser` ausführen. |
| `Anmeldung an Azure fehlgeschlagen oder abgebrochen` | Anmeldung wiederholen (`Connect-AzAccount`) und das richtige Konto wählen. |
| `-WorkspaceId fehlt` | `-WorkspaceId` angeben oder mit `-SampleData` Beispieldaten erzeugen. |
| `Kein Zugriff auf Log-Analytics-Workspace` | Rolle „Log Analytics Reader“ auf dem Workspace zuweisen lassen. |
| `Log-Analytics-Workspace '<id>' nicht gefunden` | Workspace-ID prüfen und mit dem Konto anmelden, das Zugriff auf das Abonnement hat. |
| `Log Analytics antwortet nicht` | Kurz warten und erneut starten; bei Dauerfehler Netzwerk und Dienststatus prüfen. |
| `Zu viele Daten ...` | Zeitraum mit `-Last` oder `-From`/`-To` verkleinern oder mit `-GatewayName` eingrenzen. |
| `-Last und -From/-To sind nicht kombinierbar` bzw. `-From und -To sind nur zusammen gültig` | Entweder `-Last` oder beide Parameter `-From` und `-To` verwenden. |
| `-From muss vor -To liegen.` bzw. `-To liegt in der Zukunft.` | `-From` zeitlich vor `-To` legen und ein `-To` in der Vergangenheit oder jetzt wählen. |
| `Ungültiger Wert für -Last` | Werte von `1h` bis `90d` verwenden, z. B. `24h` oder `7d`. |

## Keine Daten? Prüfliste

1. Diagnoseeinstellung „Application Gateway Firewall Log“ des Gateways sendet an diesen Workspace.
2. Der Application Gateway hat eine WAF-Policy zugeordnet.
3. Der Zeitraum ist passend gewählt (mit `-Last 7d` erweitern).

## Für Entwickler

Siehe `CLAUDE.md` (Befehle, Tests, Konventionen) und `docs/specs/`. Das Lieferpaket entsteht mit `pwsh -File tools/New-ReleaseZip.ps1`.
