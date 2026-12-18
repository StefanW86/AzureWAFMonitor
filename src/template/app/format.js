const numberFormat = new Intl.NumberFormat('de-DE')

export function formatNumber(value) {
  return numberFormat.format(value)
}

/** Score with two decimals and a decimal comma. */
export function formatScore(score) {
  return score.toFixed(2).replace('.', ',')
}

const pad = (value) => String(value).padStart(2, '0')

/** Zero-padded [day, month, year, hours, minutes, seconds] in 'utc' or 'local'. */
export function dateParts(iso, zone) {
  const date = new Date(iso)
  const u = zone === 'utc' ? 'UTC' : ''
  return [
    date[`get${u}Date`](),
    date[`get${u}Month`]() + 1,
    date[`get${u}FullYear`](),
    date[`get${u}Hours`](),
    date[`get${u}Minutes`](),
    date[`get${u}Seconds`](),
  ].map(pad)
}

function formatDateTime(iso, zone, withSeconds) {
  const [day, month, year, hours, minutes, seconds] = dateParts(iso, zone)
  const time = `${day}.${month}.${year} ${hours}:${minutes}`
  return withSeconds ? `${time}:${seconds}` : time
}

/** dd.MM.yyyy HH:mm:ss; zone is 'utc' or 'local'. */
export function formatTime(iso, zone) {
  return formatDateTime(iso, zone, true)
}

/** dd.MM.yyyy HH:mm; zone is 'utc' or 'local'. */
export function formatMinute(iso, zone) {
  return formatDateTime(iso, zone, false)
}

/** Range {from, to} in epoch minutes: HH:mm–HH:mm on one day, else with dates. */
export function formatRange({ from, to }, zone) {
  const [fromDate, fromTime] = formatMinute(new Date(from * 60000).toISOString(), zone).split(' ')
  const [toDate, toTime] = formatMinute(new Date(to * 60000).toISOString(), zone).split(' ')
  return fromDate === toDate
    ? `${fromTime}–${toTime}`
    : `${fromDate} ${fromTime}–${toDate} ${toTime}`
}

/** Matched variable as MatchVar:Selector, or – without one. */
export function formatMatchVariable({ matchVar, selector }) {
  return matchVar ? `${matchVar}${selector ? `:${selector}` : ''}` : '–'
}
