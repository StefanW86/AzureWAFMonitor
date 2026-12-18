import { roundTime } from '#app/filter.js'
import { dateParts, formatMinute, formatRange } from '#app/format.js'

export const toMinute = (iso) => Date.parse(iso) / 60000

/** Epoch minute as a datetime-local value (YYYY-MM-DDTHH:mm) in 'utc' or 'local'. */
export function toInputValue(minute, zone) {
  const [day, month, year, hours, minutes] = dateParts(new Date(minute * 60000).toISOString(), zone)
  return `${year}-${month}-${day}T${hours}:${minutes}`
}

/** datetime-local value in 'utc' or 'local' as epoch minute; null when empty. */
export function parseInputValue(text, zone) {
  if (!text) return null
  return Math.floor(Date.parse(zone === 'utc' ? `${text}Z` : text) / 60000)
}

/**
 * Turns the Von/Bis texts into {time} or {error, field}. An empty field stands for the
 * start or end of the data; both empty clear the range.
 */
export function resolveRange(fromText, toText, zone, meta) {
  if (!fromText && !toText) return { time: null }
  // The data range may carry seconds; the range filter works in whole minutes.
  const dataFrom = Math.floor(toMinute(meta.from))
  const dataTo = Math.ceil(toMinute(meta.to))
  const from = parseInputValue(fromText, zone) ?? dataFrom
  const to = parseInputValue(toText, zone) ?? dataTo
  if (from >= to) return { error: 'Bis muss nach Von liegen.', field: 'to' }
  if (to <= dataFrom || from >= dataTo) {
    const range = `${formatMinute(meta.from, zone)} – ${formatMinute(meta.to, zone)}`
    return { error: `Zeitraum liegt außerhalb der Daten (${range}).`, field: 'from' }
  }
  return { time: { from, to } }
}

/** Notice for a range off the bucket grid; null when the range is on it or missing. */
export function roundingHint(time, step, zone) {
  const rounded = roundTime(time, step)
  if (!rounded || (rounded.from === time.from && rounded.to === time.to)) return null
  const grid = step < 60 ? `${step} min` : `${step / 60} h`
  return `Kacheln, Zeitachse und Top-Listen gerundet auf ${formatRange(rounded, zone)} (Raster ${grid}). Events minutengenau.`
}
