import { useState } from 'preact/hooks'
import { html } from '#app/html.js'
import { resolveRange, toInputValue } from '#app/timeRange.js'

/** Von/Bis fields; the parent remounts them (key) whenever the range or the zone changes. */
export function TimeRangeFields({ time, zone, meta, onRange }) {
  const initial = (minute) => (time ? toInputValue(minute, zone) : '')
  const [texts, setTexts] = useState({ from: initial(time?.from), to: initial(time?.to) })
  const [error, setError] = useState(null)
  const limits = {
    min: toInputValue(Date.parse(meta.from) / 60000, zone),
    max: toInputValue(Date.parse(meta.to) / 60000, zone),
  }

  const change = (field, value) => {
    const next = { ...texts, [field]: value }
    setTexts(next)
    const result = resolveRange(next.from, next.to, zone, meta)
    setError(result.error ? result : null)
    if (!result.error) onRange(result.time)
  }

  const field = (name, label) => {
    const invalid = error?.field === name
    return html`
      <div class="time-field">
        <label class="select-label">
          ${label}
          <input
            type="datetime-local"
            class="time-input mono"
            value=${texts[name]}
            min=${limits.min}
            max=${limits.max}
            aria-invalid=${invalid ? 'true' : undefined}
            aria-describedby=${invalid ? 'time-error' : undefined}
            onChange=${(event) => change(name, event.target.value)}
          />
        </label>
        ${invalid && html`<span id="time-error" class="time-error" role="alert">${error.error}</span>`}
      </div>
    `
  }

  return html`${field('from', 'Von')}${field('to', 'Bis')}`
}
