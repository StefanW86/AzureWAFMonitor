const TOP_DIMS = ['rule', 'ip', 'host', 'uri']
const TOP_LIMIT = 10

function topAction(actions) {
  return Object.entries(actions).reduce((best, entry) => (entry[1] > best[1] ? entry : best))[0]
}

/**
 * Aggregates the facts for the filter {filters: {dim: [value]}, time: {from, to} | null}.
 * Values of one dimension combine with OR, dimensions with AND; time is [from, to) in epoch minutes.
 * The series ignores the time range, so a selection on the chart does not shrink the chart itself.
 * A top list ignores the filter of its own dimension, so further values can be added to it.
 */
export function aggregate(model, { filters = {}, time = null } = {}) {
  const { dims, facts } = model
  const allowed = Object.entries(filters).map(([dim, values]) => [
    dim,
    new Set(values.map((value) => dims[dim].indexOf(value))),
  ])
  const totals = { events: 0, Blocked: 0, Matched: 0, Detected: 0 }
  const counts = Object.fromEntries(TOP_DIMS.map((dim) => [dim, new Map()]))
  const filtered = { ip: new Set(), rule: new Set() }
  const buckets = new Map()

  for (let i = 0; i < facts.n.length; i++) {
    const misses = allowed.filter(([dim, indexes]) => !indexes.has(facts[dim][i]))
    const matchesAll = misses.length === 0
    if (!matchesAll && (misses.length > 1 || !TOP_DIMS.includes(misses[0][0]))) continue
    const n = facts.n[i]
    const t = facts.t[i]
    const action = dims.action[facts.action[i]]
    if (matchesAll) {
      const bucket = buckets.get(t) ?? { t, byAction: {} }
      bucket.byAction[action] = (bucket.byAction[action] ?? 0) + n
      buckets.set(t, bucket)
    }
    if (time && (t < time.from || t >= time.to)) continue

    if (matchesAll) {
      totals.events += n
      if (action in totals) totals[action] += n
      filtered.ip.add(facts.ip[i])
      filtered.rule.add(facts.rule[i])
    }
    for (const dim of TOP_DIMS) {
      if (!matchesAll && misses[0][0] !== dim) continue
      const entry = counts[dim].get(facts[dim][i]) ?? { count: 0, actions: {} }
      entry.count += n
      entry.actions[action] = (entry.actions[action] ?? 0) + n
      counts[dim].set(facts[dim][i], entry)
    }
  }

  const tops = Object.fromEntries(
    TOP_DIMS.map((dim) => [
      dim,
      [...counts[dim]]
        .sort((a, b) => b[1].count - a[1].count)
        .slice(0, TOP_LIMIT)
        .map(([index, entry]) => ({
          value: dims[dim][index],
          count: entry.count,
          action: topAction(entry.actions),
        })),
    ]),
  )
  return {
    kpis: {
      events: totals.events,
      blocked: totals.Blocked,
      matched: totals.Matched,
      detected: totals.Detected,
      ips: filtered.ip.size,
      rules: filtered.rule.size,
    },
    tops,
    series: [...buckets.values()].sort((a, b) => a.t - b.t),
  }
}

function uriPath(uri) {
  const path = uri.split('?')[0].replace(/^[a-z][a-z0-9+.-]*:\/\/[^/]*/i, '')
  return path || '/'
}

const eventFields = {
  action: (event) => event.action,
  rule: (event) => event.ruleId,
  ip: (event) => event.ip,
  host: (event) => event.host,
  uri: (event) => uriPath(event.uri),
  gateway: (event) => event.gateway,
  policy: (event) => event.policy,
}

export function matchEvent(event, filters, time) {
  if (time) {
    const minute = Math.floor(Date.parse(event.t) / 60000)
    if (minute < time.from || minute >= time.to) return false
  }
  return Object.entries(filters).every(([dim, values]) => values.includes(eventFields[dim](event)))
}

const candidateFields = {
  rule: (candidate) => [candidate.ruleId],
  gateway: (candidate) => [candidate.gateway],
  policy: (candidate) => [candidate.policy],
  ip: (candidate) => candidate.ipList,
}

export function matchCandidate(candidate, filters) {
  return Object.entries(filters).every(
    ([dim, values]) =>
      !(dim in candidateFields) || candidateFields[dim](candidate).some((v) => values.includes(v)),
  )
}
