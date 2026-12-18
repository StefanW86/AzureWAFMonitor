export const model = JSON.parse(document.getElementById('waf-data').textContent)

/** The embedded events of each request (transaction id), in model order. */
export const eventsByTx = new Map()
for (const event of model.events) {
  if (!eventsByTx.has(event.tx)) eventsByTx.set(event.tx, [])
  eventsByTx.get(event.tx).push(event)
}
