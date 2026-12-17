import { formatNumber } from '#app/format.js'
import { html } from '#app/html.js'

export function TruncatedBanner({ meta }) {
  if (!meta.truncated) return null
  const counts = `${formatNumber(meta.embeddedEvents)} von ${formatNumber(meta.totalEvents)}`
  return html`
    <div class="banner" role="status">
      Eventliste gekürzt: ${counts} Events eingebettet. Kacheln, Zeitachse, Top-Listen und
      FP-Kandidaten beruhen auf allen Events.
    </div>
  `
}
