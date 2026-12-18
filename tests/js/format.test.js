import assert from 'node:assert/strict'
import { test } from 'node:test'
import { formatNumber, formatTime } from '#app/format.js'

test('formatNumber groups thousands with a dot', () => {
  assert.equal(formatNumber(8412), '8.412')
})

test('formatTime renders UTC as dd.MM.yyyy HH:mm:ss', () => {
  assert.equal(formatTime('2026-12-16T09:41:07Z', 'utc'), '16.12.2026 09:41:07')
})
