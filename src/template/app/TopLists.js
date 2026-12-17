import { formatNumber } from '#app/format.js'
import { html } from '#app/html.js'
import { NoMatch } from '#app/NoMatch.js'

const lists = [
  ['rule', 'Top-Regeln'],
  ['ip', 'Top-Client-IPs'],
  ['host', 'Top-Hosts'],
  ['uri', 'Top-URIs'],
]
const actionColors = { Blocked: '#e5484d', Matched: '#d9951c', Detected: '#3b82f6' }
const otherColor = '#8a94ad'

export function TopLists({ state, actions, agg }) {
  if (agg.kpis.events === 0) {
    return html`<section class="panel"><${NoMatch} actions=${actions} /></section>`
  }
  return html`
    <div class="toplists">
      ${lists.map(([dim, title]) => {
        const entries = agg.tops[dim]
        return html`
          <section class="panel" aria-label=${title}>
            <h2>${title}</h2>
            ${entries.map((entry) => {
              const pressed = state.filters[dim]?.includes(entry.value) ?? false
              return html`
                <button
                  type="button"
                  class="top-row"
                  aria-pressed=${pressed}
                  onClick=${() => (pressed ? actions.removeFilter(dim, entry.value) : actions.addFilter(dim, entry.value))}
                >
                  <span
                    class="top-bar"
                    style=${{
                      width: `${(entry.count / entries[0].count) * 100}%`,
                      background: actionColors[entry.action] ?? otherColor,
                    }}
                  ></span>
                  <span class="top-label mono" title=${entry.value}>${entry.value}</span>
                  <span class="top-count">${formatNumber(entry.count)}</span>
                </button>
              `
            })}
          </section>
        `
      })}
    </div>
  `
}
