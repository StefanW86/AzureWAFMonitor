import { formatNumber } from '#app/format.js'
import { html } from '#app/html.js'
import { NoMatch } from '#app/NoMatch.js'

const tiles = [
  ['events', 'Events', null],
  ['blocked', 'Blocked', '#ff8a8f'],
  ['matched', 'Matched', '#f5b94a'],
  ['detected', 'Detected', '#7fb0ff'],
  ['ips', 'Client-IPs', null],
  ['rules', 'Regeln', null],
]

export function Kpis({ agg, actions }) {
  if (agg.kpis.events === 0) {
    return html`<section class="panel"><${NoMatch} actions=${actions} /></section>`
  }
  return html`
    <section class="kpis">
      ${tiles.map(
        ([key, label, color]) => html`
          <div class="kpi" role="group" aria-label=${label}>
            <div class="kpi-label">${label}</div>
            <div class="kpi-value" style=${color && { color }}>${formatNumber(agg.kpis[key])}</div>
          </div>
        `,
      )}
    </section>
  `
}
