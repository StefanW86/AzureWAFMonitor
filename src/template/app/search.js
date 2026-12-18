import { matchEvent } from '#app/filter.js'

export const MAX_ROWS = 200

const SEARCH_FIELDS = ['ip', 'host', 'uri', 'ruleId', 'message', 'selector']

/** Filters like the dashboard, then searches the text; returns the newest MAX_ROWS hits and the hit count. */
export function searchEvents(events, filters, time, query) {
  const needle = query.trim().toLowerCase()
  const hits = events
    .filter((event) => matchEvent(event, filters, time))
    .filter(
      (event) =>
        !needle ||
        SEARCH_FIELDS.some((field) => (event[field] ?? '').toLowerCase().includes(needle)),
    )
    .sort((a, b) => Date.parse(b.t) - Date.parse(a.t))
  return { rows: hits.slice(0, MAX_ROWS), total: hits.length }
}
