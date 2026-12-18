const contributes = (event) => event.action === 'Matched' || event.action === 'Detected'

/**
 * Why the events of one request were blocked: the Blocked event as `rule`. With a score it is
 * the anomaly evaluation and the Matched/Detected events are its `triggers`; without a score
 * the rule blocked directly and there are none. Null if nothing was blocked.
 */
export function blockReason(events) {
  const rule = events.find((event) => event.action === 'Blocked')
  if (!rule) return null
  const triggers =
    rule.score == null ? [] : events.filter((event) => event !== rule && contributes(event))
  return { rule, triggers }
}
