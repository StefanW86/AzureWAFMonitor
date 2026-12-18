import { useState } from 'preact/hooks'
import { ActionBadge } from '#app/ActionBadge.js'
import { blockReason } from '#app/blockReason.js'
import { FilterValue } from '#app/FilterValue.js'
import { uriPath } from '#app/filter.js'
import { formatNumber, formatTime } from '#app/format.js'
import { html } from '#app/html.js'
import { eventsByTx } from '#app/model.js'
import { Pager, usePager } from '#app/Pager.js'
import { SearchForm } from '#app/SearchForm.js'
import { searchEvents } from '#app/search.js'

function Triggers({ event, actions }) {
  const triggers = blockReason(eventsByTx.get(event.tx) ?? [])?.triggers ?? []
  if (triggers.length === 0) return null
  const ids = [...new Set(triggers.map((trigger) => trigger.ruleId))]
  return html`
    <div class="event-triggers">
      Auslöser: ${ids.map(
        (id, index) => html`
          ${index > 0 && ', '}
          <${FilterValue} key=${id} mono label=${`Filter Regel ${id}`} onFilter=${() => actions.addFilter('rule', id)}>
            ${id}
          <//>
        `,
      )}
    </div>
  `
}

export function EventSearch({ model, state, actions }) {
  const [query, setQuery] = useState('')
  const hits = searchEvents(model.events, state.filters, state.time, query)
  const pager = usePager(hits, 'waf.pageSize.events', [state.filters, state.time, query])

  return html`
    <section class="panel events" aria-labelledby="events-title">
      <h2 id="events-title">Events durchsuchen</h2>
      <${SearchForm}
        id="event-query"
        label="Suchbegriff"
        placeholder="IP, Host, URI, Regel, Meldung oder Selector"
        onSearch=${setQuery}
      />
      <p class="events-count">${formatNumber(hits.length)} Events</p>
      <table class="events-table">
        <thead>
          <tr>
            <th>Zeit</th><th>Aktion</th><th>Regel</th><th>Client-IP</th><th>Host</th><th>URI</th><th>Meldung</th>
          </tr>
        </thead>
        <tbody>
          ${pager.rows.map(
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
                <td>
                  <${FilterValue} onFilter=${() => actions.addFilter('rule', event.ruleId)}>${event.message}<//>
                  ${event.action === 'Blocked' && html`<${Triggers} event=${event} actions=${actions} />`}
                </td>
              </tr>
            `,
          )}
        </tbody>
      </table>
      <${Pager} pager=${pager} label="Seiten Events" />
    </section>
  `
}
