import assert from 'node:assert/strict'
import { test } from 'node:test'
import { searchCandidates, searchEvents } from '#app/search.js'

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
  const rows = searchEvents(events, {}, null, 'CHECKOUT')
  assert.equal(rows.length, 2)
  assert.deepEqual(
    rows.map((row) => row.ip),
    ['203.0.113.20', '203.0.113.10'],
  )
})

test('search combines with filters and finds the rule id', () => {
  const rows = searchEvents(events, { ip: ['203.0.113.20'] }, null, '942100')
  assert.equal(rows.length, 1)
  assert.equal(rows[0].uri, '/CheckOut/pay')
})

test('search also matches host, message and selector', () => {
  assert.equal(searchEvents(events, {}, null, 'SHOP.example').length, 4)
  assert.equal(
    searchEvents(
      [event('2026-01-01T10:00:00Z', 'a', '/', '1', 'SQL Injection')],
      {},
      null,
      'sql inj',
    ).length,
    1,
  )
  assert.equal(searchEvents(events, {}, null, 'q').length, 4)
  assert.equal(searchEvents(events, {}, null, 'nothing').length, 0)
})

test('an empty search returns all filtered events, newest first', () => {
  const rows = searchEvents(events, {}, null, '')
  assert.equal(rows.length, 4)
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
  const total = searchEvents(events, {}, { from, to: from + 120 }, '').length
  assert.equal(total, 2)
})

test('all 250 hits are returned, newest first', () => {
  const many = Array.from({ length: 250 }, (_, i) =>
    event(new Date(Date.UTC(2026, 0, 1, 0, i)).toISOString(), 'ip', '/', '1'),
  )
  const rows = searchEvents(many, {}, null, '')
  assert.equal(rows.length, 250)
  assert.equal(rows[0].t, many[249].t)
})

const candidate = (id, extra) => ({
  id,
  ruleId: '942100',
  ruleGroup: 'SQLI',
  matchVar: 'REQUEST_COOKIES',
  selectorKey: 'sessionId',
  policy: 'waf-pol-shop',
  sampleValues: ['abc'],
  sampleUris: ['/checkout'],
  hostList: ['shop.example'],
  ipList: ['203.0.113.10'],
  ...extra,
})

test('the candidate search covers hosts, sample values and ips, ignoring case', () => {
  const candidates = [
    candidate('c1', { hostList: ['API.contoso.example'] }),
    candidate('c2', { sampleValues: ['DROP table'] }),
    candidate('c3', { ipList: ['198.51.100.7'] }),
  ]
  const ids = (query) => searchCandidates(candidates, query).map((c) => c.id)
  assert.deepEqual(ids('api.CONTOSO'), ['c1'])
  assert.deepEqual(ids('drop TABLE'), ['c2'])
  assert.deepEqual(ids('198.51.100'), ['c3'])
  assert.deepEqual(ids('sessionid'), ['c1', 'c2', 'c3'])
  assert.deepEqual(ids('  '), ['c1', 'c2', 'c3'])
  assert.deepEqual(ids('nothing'), [])
})

test('the candidate search tolerates missing lists', () => {
  const old = candidate('c1', { hostList: undefined })
  assert.deepEqual(searchCandidates([old], 'shop.example'), [])
  assert.deepEqual(searchCandidates([old], 'checkout'), [old])
})
