import { formatMinute } from '#app/format.js'
import { html } from '#app/html.js'

export function EmptyState({ meta, tz }) {
  const range = `${formatMinute(meta.from, tz)} – ${formatMinute(meta.to, tz)}${tz === 'utc' ? ' UTC' : ''}`
  return html`
    <section class="panel empty">
      <h2>Keine WAF-Logs im Zeitraum</h2>
      <p>
        In der Tabelle <span class="mono">AzureDiagnostics</span> (Kategorie${' '}
        <span class="mono">ApplicationGatewayFirewallLog</span>) bzw.${' '}
        <span class="mono">AGWFirewallLogs</span> gibt es für ${range} keine Einträge.
      </p>
      <p>Bitte prüfen:</p>
      <ol>
        <li>Diagnoseeinstellung „Application Gateway Firewall Log“ ist aktiv und auf diesen Workspace gerichtet</li>
        <li>Eine WAF-Policy ist dem Gateway zugeordnet, im Modus Detection oder Prevention</li>
        <li>Der Zeitraum passt, ggf. mit <span class="mono">-Last 30d</span> verlängern</li>
      </ol>
    </section>
  `
}
