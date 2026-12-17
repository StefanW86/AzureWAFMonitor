import { useState } from 'preact/hooks'
import { ActionBadge } from '#app/ActionBadge.js'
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
      <p class="events-count" role="status">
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
                <td><${ActionBadge} action=${event.action} /></td>
                <td class="mono">${event.ruleId}</td>
                <td>
                  <button
                    type="button"
                    class="link-button mono"
                    onClick=${(click) => {
                      click.stopPropagation()
                      actions.addFilter('ip', event.ip)
                    }}
                  >
                    ${event.ip}
                  </button>
                </td>
                <td class="mono">${event.host}</td>
                <td class="mono events-uri">${event.uri}</td>
                <td>${event.message}</td>
              </tr>
            `,
          )}
        </tbody>
      </table>
    </section>
  `
}
