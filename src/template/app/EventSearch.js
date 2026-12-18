import { useState } from 'preact/hooks'
import { ActionBadge } from '#app/ActionBadge.js'
import { FilterValue } from '#app/FilterValue.js'
import { uriPath } from '#app/filter.js'
import { formatNumber, formatTime } from '#app/format.js'
import { html } from '#app/html.js'
import { MAX_ROWS, searchEvents } from '#app/search.js'

export function EventSearch({ model, state, actions }) {
  const [text, setText] = useState('')
  const [query, setQuery] = useState('')
  const { rows, total } = searchEvents(model.events, state.filters, state.time, query)
  const search = (event) => {
    event.preventDefault()
    setQuery(text)
  }

  return html`
    <section class="panel events" aria-labelledby="events-title">
      <h2 id="events-title">Events durchsuchen</h2>
      <form class="events-form" onSubmit=${search}>
        <label class="visually-hidden" for="event-query">Suchbegriff</label>
        <input
          id="event-query"
          type="search"
          placeholder="IP, Host, URI, Regel, Meldung oder Selector"
          value=${text}
          onInput=${(event) => setText(event.target.value)}
        />
        <button type="submit" class="button">Suchen</button>
      </form>
      <p class="events-count">
        ${formatNumber(total)} Events${total > MAX_ROWS ? ` · Zeige ${MAX_ROWS} von ${formatNumber(total)} – Suche eingrenzen` : ''}
      </p>
      <table class="events-table">
        <thead>
          <tr>
            <th>Zeit</th><th>Aktion</th><th>Regel</th><th>Client-IP</th><th>Host</th><th>URI</th><th>Meldung</th>
          </tr>
        </thead>
        <tbody>
          ${rows.map(
            (event, index) => html`
              <tr
                key=${index}
                tabindex="0"
                onClick=${() => actions.openRequest(event.tx)}
                onKeyDown=${(key) => key.target === key.currentTarget && key.key === 'Enter' && actions.openRequest(event.tx)}
              >
                <td class="mono">${formatTime(event.t, state.tz)}</td>
                <td>
                  <${FilterValue}
                    label=${`Filter Aktion ${event.action}`}
                    onFilter=${() => actions.addFilter('action', event.action)}
                  >
                    <${ActionBadge} action=${event.action} />
                  <//>
                </td>
                <td><${FilterValue} mono onFilter=${() => actions.addFilter('rule', event.ruleId)}>${event.ruleId}<//></td>
                <td><${FilterValue} mono onFilter=${() => actions.addFilter('ip', event.ip)}>${event.ip}<//></td>
                <td><${FilterValue} mono onFilter=${() => actions.addFilter('host', event.host)}>${event.host}<//></td>
                <td class="events-uri">
                  <${FilterValue} mono onFilter=${() => actions.addFilter('uri', uriPath(event.uri))}>${event.uri}<//>
                </td>
                <td><${FilterValue} onFilter=${() => actions.addFilter('rule', event.ruleId)}>${event.message}<//></td>
              </tr>
            `,
          )}
        </tbody>
      </table>
    </section>
  `
}
