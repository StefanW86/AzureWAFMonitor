import assert from 'node:assert/strict'
import { test } from 'node:test'
import { parseInputValue, resolveRange, roundingHint, toInputValue } from '#app/timeRange.js'

const minute = (iso) => Date.parse(iso) / 60000
const meta = { from: '2026-12-16T00:00:00Z', to: '2026-12-17T00:00:00Z', stepMinutes: 5 }

test('input values are minutes in UTC', () => {
  assert.equal(toInputValue(minute('2026-12-16T08:07:00Z'), 'utc'), '2026-12-16T08:07')
  assert.equal(parseInputValue('2026-12-16T08:07', 'utc'), minute('2026-12-16T08:07:00Z'))
  assert.equal(parseInputValue('', 'utc'), null)
})

test('local input values round-trip', () => {
  const value = minute('2026-12-16T08:07:00Z')
  assert.equal(parseInputValue(toInputValue(value, 'local'), 'local'), value)
})

test('a valid range becomes epoch minutes', () => {
  assert.deepEqual(resolveRange('2026-12-16T08:07', '2026-12-16T11:23', 'utc', meta), {
    time: { from: minute('2026-12-16T08:07:00Z'), to: minute('2026-12-16T11:23:00Z') },
  })
})

test('empty fields mean the data range; both empty clear the range', () => {
  assert.deepEqual(resolveRange('', '2026-12-16T11:23', 'utc', meta), {
    time: { from: minute('2026-12-16T00:00:00Z'), to: minute('2026-12-16T11:23:00Z') },
  })
  assert.deepEqual(resolveRange('2026-12-16T08:07', '', 'utc', meta), {
    time: { from: minute('2026-12-16T08:07:00Z'), to: minute('2026-12-17T00:00:00Z') },
  })
  assert.deepEqual(resolveRange('', '', 'utc', meta), { time: null })
})

test('Bis before or equal to Von is rejected at Bis', () => {
  assert.deepEqual(resolveRange('2026-12-16T14:30', '2026-12-16T13:15', 'utc', meta), {
    error: 'Bis muss nach Von liegen.',
    field: 'to',
  })
  assert.equal(resolveRange('2026-12-16T14:30', '2026-12-16T14:30', 'utc', meta).field, 'to')
})

test('a range without overlap with the data is rejected', () => {
  const expected = {
    error: 'Zeitraum liegt außerhalb der Daten (16.12.2026 00:00 – 17.12.2026 00:00).',
    field: 'from',
  }
  assert.deepEqual(resolveRange('2026-12-17T00:00', '2026-12-17T02:00', 'utc', meta), expected)
  assert.deepEqual(resolveRange('2026-12-15T20:00', '2026-12-16T00:00', 'utc', meta), expected)
  assert.ok(resolveRange('2026-12-15T20:00', '2026-12-16T00:01', 'utc', meta).time)
})

test('the hint names the rounded range and the step', () => {
  const time = { from: minute('2026-12-16T08:07:00Z'), to: minute('2026-12-16T11:23:00Z') }
  assert.equal(
    roundingHint(time, 5, 'utc'),
    'Kacheln, Zeitachse und Top-Listen gerundet auf 08:05–11:25 (Raster 5 min). Events minutengenau.',
  )
  assert.equal(
    roundingHint(time, 60, 'utc'),
    'Kacheln, Zeitachse und Top-Listen gerundet auf 08:00–12:00 (Raster 1 h). Events minutengenau.',
  )
})

test('the hint shows the date when the rounded range spans days', () => {
  const time = { from: minute('2026-12-16T23:07:00Z'), to: minute('2026-12-17T01:10:00Z') }
  assert.equal(
    roundingHint(time, 360, 'utc'),
    'Kacheln, Zeitachse und Top-Listen gerundet auf 16.12.2026 18:00–17.12.2026 06:00 (Raster 6 h). Events minutengenau.',
  )
})

test('no hint for a range on the grid or without a range', () => {
  const time = { from: minute('2026-12-16T08:05:00Z'), to: minute('2026-12-16T11:25:00Z') }
  assert.equal(roundingHint(time, 5, 'utc'), null)
  assert.equal(roundingHint(null, 5, 'utc'), null)
})

test('a data range with seconds gives whole minutes for an empty field', () => {
  const withSeconds = { ...meta, from: '2026-12-16T00:00:42Z', to: '2026-12-17T00:00:42Z' }
  assert.deepEqual(resolveRange('', '2026-12-16T11:23', 'utc', withSeconds), {
    time: { from: minute('2026-12-16T00:00:00Z'), to: minute('2026-12-16T11:23:00Z') },
  })
  assert.deepEqual(resolveRange('2026-12-16T08:07', '', 'utc', withSeconds), {
    time: { from: minute('2026-12-16T08:07:00Z'), to: minute('2026-12-17T00:01:00Z') },
  })
})
