import { html } from '#app/html.js'

export function ActionBadge({ action }) {
  return html`<span class=${`badge badge-${action.toLowerCase()}`}>${action}</span>`
}
