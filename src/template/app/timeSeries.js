// Epoch minutes, buckets aligned to the step like the facts.

// Dense bucket series from `from` to `to` (ISO strings); buckets without events are empty.
export function fillSeries(series, from, to, step) {
  const byT = new Map(series.map((bucket) => [bucket.t, bucket]))
  const start = Math.floor(Date.parse(from) / 60000 / step) * step
  const end = Date.parse(to) / 60000
  const dense = []
  for (let t = start; t < end; t += step) dense.push(byT.get(t) ?? { t, byAction: {} })
  return dense
}

// Indexes of the first and last bucket touched by time {from, to}; null if none.
export function selectionRange(series, step, time) {
  if (!time || series.length === 0) return null
  const origin = series[0].t
  const from = Math.max(0, Math.floor((time.from - origin) / step))
  const to = Math.min(series.length - 1, Math.ceil((time.to - origin) / step) - 1)
  return from <= to ? { from, to } : null
}
