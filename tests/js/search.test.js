import assert from 'node:assert/strict'
import { test } from 'node:test'
import { searchEvents } from '#app/search.js'

const event = (t, ip, uri, ruleId, message = 'm', extra = {}) => ({
  t,
  action: 'Matched',
  ruleId,
  ip,
  host: 'shop.example.com',
  uri,
  selector: 'q',
  message,
  ...extra,
})

const events = [
  event('2026-01-01T10:00:00Z', '203.0.113.10', '/checkout?step=1', '942100'),
  event('2026-01-01T12:00:00Z', '203.0.113.20', '/CheckOut/pay', '942100'),
  event('2026-01-01T11:00:00Z', '203.0.113.20', '/home', '920230'),
  event('2026-01-01T09:00:00Z', '203.0.113.30', '/home', '913100'),
]

test('search is case-insensitive over the substring of the uri', () => {
  const { rows, total } = searchEvents(events, {}, null, 'CHECKOUT')
  assert.equal(total, 2)
  assert.deepEqual(
    rows.map((row) => row.ip),
    ['203.0.113.20', '203.0.113.10'],
  )
})

test('search combines with filters and finds the rule id', () => {
  const { rows } = searchEvents(events, { ip: ['203.0.113.20'] }, null, '942100')
  assert.equal(rows.length, 1)
  assert.equal(rows[0].uri, '/CheckOut/pay')
})

test('search also matches host, message and selector', () => {
  assert.equal(searchEvents(events, {}, null, 'SHOP.example').total, 4)
  assert.equal(
    searchEvents(
      [event('2026-01-01T10:00:00Z', 'a', '/', '1', 'SQL Injection')],
      {},
      null,
      'sql inj',
    ).total,
    1,
  )
  assert.equal(searchEvents(events, {}, null, 'q').total, 4)
  assert.equal(searchEvents(events, {}, null, 'nothing').total, 0)
})

test('an empty search returns all filtered events, newest first', () => {
  const { rows, total } = searchEvents(events, {}, null, '')
  assert.equal(total, 4)
  assert.deepEqual(
    rows.map((row) => row.t),
    [
      '2026-01-01T12:00:00Z',
      '2026-01-01T11:00:00Z',
      '2026-01-01T10:00:00Z',
      '2026-01-01T09:00:00Z',
    ],
  )
})

test('the filter time range applies', () => {
  const from = Date.parse('2026-01-01T11:00:00Z') / 60000
  const { total } = searchEvents(events, {}, { from, to: from + 120 }, '')
  assert.equal(total, 2)
})

test('250 hits yield 200 rows and total 250', () => {
  const many = Array.from({ length: 250 }, (_, i) =>
    event(new Date(Date.UTC(2026, 0, 1, 0, i)).toISOString(), 'ip', '/', '1'),
  )
  const { rows, total } = searchEvents(many, {}, null, '')
  assert.equal(rows.length, 200)
  assert.equal(total, 250)
  assert.equal(rows[0].t, many[249].t)
})
