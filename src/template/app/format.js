const numberFormat = new Intl.NumberFormat('de-DE')

export function formatNumber(value) {
  return numberFormat.format(value)
}

/** Score with two decimals and a decimal comma. */
export function formatScore(score) {
  return score.toFixed(2).replace('.', ',')
}

const pad = (value) => String(value).padStart(2, '0')

function formatDateTime(iso, zone, withSeconds) {
  const date = new Date(iso)
  const u = zone === 'utc' ? 'UTC' : ''
  const [day, month, year, hours, minutes, seconds] = [
    date[`get${u}Date`](),
    date[`get${u}Month`]() + 1,
    date[`get${u}FullYear`](),
    date[`get${u}Hours`](),
    date[`get${u}Minutes`](),
    date[`get${u}Seconds`](),
  ].map(pad)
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
