import { html } from '#app/html.js'

export function NoMatch({ actions }) {
  return html`
    <div class="no-match">
      <span>Keine Events für diese Filter</span>
      <button type="button" class="button" onClick=${actions.resetFilters}>Filter zurücksetzen</button>
    </div>
  `
}
