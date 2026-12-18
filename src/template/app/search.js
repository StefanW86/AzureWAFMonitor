import { matchEvent } from '#app/filter.js'

const EVENT_FIELDS = ['ip', 'host', 'uri', 'ruleId', 'message', 'selector']
const CANDIDATE_FIELDS = ['ruleId', 'ruleGroup', 'matchVar', 'selectorKey', 'policy']
const CANDIDATE_LISTS = ['sampleValues', 'sampleUris', 'hostList', 'ipList']

const needleOf = (query) => query.trim().toLowerCase()
const contains = (value, needle) => (value ?? '').toLowerCase().includes(needle)

/** Filters like the dashboard, then searches the text; returns all hits, newest first. */
export function searchEvents(events, filters, time, query) {
  const needle = needleOf(query)
  return (
    events
      .filter((event) => matchEvent(event, filters, time))
      .filter((event) => !needle || EVENT_FIELDS.some((field) => contains(event[field], needle)))
      // ISO UTC times sort as text.
      .sort((a, b) => (a.t < b.t ? 1 : a.t > b.t ? -1 : 0))
  )
}

/** Candidates whose fields or lists contain the text, ignoring case; order is kept. */
export function searchCandidates(candidates, query) {
  const needle = needleOf(query)
  if (!needle) return candidates
  return candidates.filter(
    (candidate) =>
      CANDIDATE_FIELDS.some((field) => contains(candidate[field], needle)) ||
      CANDIDATE_LISTS.some((list) =>
        (candidate[list] ?? []).some((value) => contains(value, needle)),
      ),
  )
}
