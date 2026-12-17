const numberFormat = new Intl.NumberFormat('de-DE')

export function formatNumber(value) {
  return numberFormat.format(value)
}

const pad = (value) => String(value).padStart(2, '0')

function formatDateTime(iso, zone, withSeconds) {
  const date = new Date(iso)
  const utc = zone === 'utc'
  const parts = utc
    ? [
        date.getUTCDate(),
        date.getUTCMonth() + 1,
        date.getUTCFullYear(),
        date.getUTCHours(),
        date.getUTCMinutes(),
        date.getUTCSeconds(),
      ]
    : [
        date.getDate(),
        date.getMonth() + 1,
        date.getFullYear(),
        date.getHours(),
        date.getMinutes(),
        date.getSeconds(),
      ]
  const [day, month, year, hours, minutes, seconds] = parts.map(pad)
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
