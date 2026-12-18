import { html } from '#app/html.js'

/** A value in a clickable row that sets a filter instead of triggering the row. */
export function FilterValue({ onFilter, label, mono = false, children }) {
  return html`
    <button
      type="button"
      class=${`filter-value${mono ? ' mono' : ''}`}
      aria-label=${label}
      onClick=${(click) => {
        click.stopPropagation()
        onFilter()
      }}
    >
      ${children}
    </button>
  `
}
