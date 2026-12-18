import { formatMinute } from '#app/format.js'
import { html } from '#app/html.js'
import { model } from '#app/model.js'
import { TimeRangeFields } from '#app/TimeRangeFields.js'
import { roundingHint } from '#app/timeRange.js'

const dimLabels = {
  action: 'Aktion',
  rule: 'Regel',
  ip: 'Client-IP',
  host: 'Host',
  uri: 'URI',
  gateway: 'Gateway',
  policy: 'Policy',
}
const selects = ['gateway', 'policy', 'host']

function timeLabel({ from, to }, tz) {
  const [fromDate, fromTime] = formatMinute(new Date(from * 60000).toISOString(), tz).split(' ')
  const [toDate, toTime] = formatMinute(new Date(to * 60000).toISOString(), tz).split(' ')
  return fromDate === toDate
    ? `Zeit ${fromTime}–${toTime}`
    : `Zeit ${fromDate} ${fromTime}–${toDate} ${toTime}`
}

function Chip({ label, onRemove }) {
  return html`
    <span class="chip">
      ${label}
      <button type="button" aria-label=${`Filter ${label} entfernen`} onClick=${onRemove}>×</button>
    </span>
  `
}

export function FilterBar({ state, actions }) {
  const hint = roundingHint(state.time, model.meta.stepMinutes, state.tz)
  const chips = Object.entries(state.filters).flatMap(([dim, values]) =>
    values.map((value) => ({ dim, value })),
  )
  return html`
    <section class="filterbar" aria-label="Filter">
      ${selects.map((dim) => {
        const values = model.dims[dim]
        return html`
          <label class="select-label">
            ${dimLabels[dim]}
            <select value="" onChange=${(e) => {
              if (e.target.value) actions.addFilter(dim, e.target.value)
              e.target.value = ''
            }}>
              <option value="">Alle (${values.length})</option>
              ${values.map((value) => html`<option value=${value}>${value}</option>`)}
            </select>
          </label>
        `
      })}
      <${TimeRangeFields}
        key=${`${state.time?.from}-${state.time?.to}-${state.tz}`}
        time=${state.time}
        zone=${state.tz}
        meta=${model.meta}
        onRange=${(time) => actions.setTimeRange(time?.from ?? null, time?.to)}
      />
      ${chips.map(
        ({ dim, value }) => html`
          <${Chip}
            label=${`${dimLabels[dim]} ${value}`}
            onRemove=${() => actions.removeFilter(dim, value)}
          />
        `,
      )}
      ${
        state.time &&
        html`<${Chip}
          label=${timeLabel(state.time, state.tz)}
          onRemove=${() => actions.setTimeRange(null)}
        />`
      }
      ${
        (chips.length > 0 || state.time) &&
        html`<button type="button" class="link-button" onClick=${actions.resetFilters}>
          Alle zurücksetzen
        </button>`
      }
      ${hint && html`<p class="filter-hint">${hint}</p>`}
    </section>
  `
}
