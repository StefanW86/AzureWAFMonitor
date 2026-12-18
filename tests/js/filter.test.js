import assert from 'node:assert/strict'
import { test } from 'node:test'
import { aggregate, matchCandidate, matchEvent, roundTime } from '#app/filter.js'

// Facts: Blocked/942100/ipA n=2, Matched/942100/ipB n=5, Matched/920230/ipA n=1.
const model = {
  meta: { stepMinutes: 10, from: '1970-01-01T01:40:00Z' },
  dims: {
    action: ['Blocked', 'Matched', 'Detected'],
    rule: ['942100', '920230'],
    ip: ['ipA', 'ipB'],
    host: ['h'],
    uri: ['/'],
    gateway: ['g'],
    policy: ['p'],
  },
  facts: {
    t: [100, 100, 130],
    action: [0, 1, 1],
    rule: [0, 0, 1],
    ip: [0, 1, 0],
    host: [0, 0, 0],
    uri: [0, 0, 0],
    gateway: [0, 0, 0],
    policy: [0, 0, 0],
    n: [2, 5, 1],
  },
}

test('aggregate sums all facts without a filter', () => {
  const { kpis } = aggregate(model, { filters: {}, time: null })
  assert.deepEqual(kpis, { events: 8, blocked: 2, matched: 6, detected: 0, ips: 2, rules: 2 })
})

test('values of one dimension combine with OR, dimensions with AND', () => {
  const events = (filters) => aggregate(model, { filters, time: null }).kpis.events
  assert.equal(events({ rule: ['942100'] }), 7)
  assert.equal(events({ rule: ['942100', '920230'] }), 8)
  assert.equal(events({ rule: ['942100'], ip: ['ipA'] }), 2)
})

test('top list is sorted descending and colored by the largest action', () => {
  const { tops } = aggregate(model, { filters: {}, time: null })
  assert.deepEqual(tops.rule, [
    { value: '942100', count: 7, action: 'Matched' },
    { value: '920230', count: 1, action: 'Matched' },
  ])
})

test('top list keeps only ten entries', () => {
  const values = Array.from({ length: 12 }, (_, i) => `r${i}`)
  const many = {
    meta: model.meta,
    dims: { ...model.dims, rule: values },
    facts: {
      ...model.facts,
      t: values.map(() => 0),
      action: values.map(() => 0),
      ip: values.map(() => 0),
      host: values.map(() => 0),
      uri: values.map(() => 0),
      gateway: values.map(() => 0),
      policy: values.map(() => 0),
      rule: values.map((_, i) => i),
      n: values.map((_, i) => i + 1),
    },
  }
  const { tops } = aggregate(many, { filters: {}, time: null })
  assert.equal(tops.rule.length, 10)
  assert.equal(tops.rule[0].value, 'r11')
})

test('time range [from, to) counts only buckets inside', () => {
  const events = (time) => aggregate(model, { filters: {}, time }).kpis.events
  assert.equal(events({ from: 100, to: 130 }), 7)
  assert.equal(events({ from: 110, to: 140 }), 1)
})

test('series ignores the time range so the chart keeps its full axis', () => {
  const { series } = aggregate(model, { filters: {}, time: { from: 100, to: 101 } })
  assert.deepEqual(series, [
    { t: 100, byAction: { Blocked: 2, Matched: 5 } },
    { t: 130, byAction: { Matched: 1 } },
  ])
})

test('matchEvent compares the URI path without host and query', () => {
  const filters = { uri: ['/checkout'] }
  assert.equal(matchEvent({ uri: 'https://shop.example.com/checkout?x=1' }, filters, null), true)
  assert.equal(matchEvent({ uri: '/checkout?x=1' }, filters, null), true)
  assert.equal(matchEvent({ uri: '/cart' }, filters, null), false)
})

test('matchEvent applies the time range by event minute', () => {
  const event = { t: '1970-01-01T01:40:30Z', uri: '/' }
  assert.equal(matchEvent(event, {}, { from: 100, to: 101 }), true)
  assert.equal(matchEvent(event, {}, { from: 101, to: 102 }), false)
})

test('roundTime widens a range to the step grid', () => {
  assert.deepEqual(roundTime({ from: 487, to: 683 }, 5), { from: 485, to: 685 })
  assert.deepEqual(roundTime({ from: 480, to: 690 }, 60), { from: 480, to: 720 })
  assert.equal(roundTime(null, 5), null)
})

test('aggregate counts a bucket whose start lies in the rounded range', () => {
  // Step 10: 101–129 rounds to 100–130, so the bucket at 100 counts and the one at 130 does not.
  const { kpis } = aggregate(model, { filters: {}, time: { from: 101, to: 129 } })
  assert.equal(kpis.events, 7)
})

const candidate = {
  ruleId: '942100',
  gateway: 'g',
  policy: 'p',
  requests: 10,
  blockedRequests: 3,
  ipList: ['1.2.3.4'],
  hostList: ['shop.example'],
  uriList: ['/cart', '/search'],
  buckets: [2, 5],
}
// Origin 100 (meta.from 01:40), step 10: buckets 2 and 5 start at 120 and 150.
const match = (filters, time = null, c = candidate) => matchCandidate(c, filters, time, model.meta)

test('matchCandidate matches IPs, hosts and uris via their lists', () => {
  assert.equal(match({ ip: ['1.2.3.4'] }), true)
  assert.equal(match({ ip: ['9.9.9.9'] }), false)
  assert.equal(match({ host: ['shop.example'] }), true)
  assert.equal(match({ host: ['other'] }), false)
  assert.equal(match({ uri: ['/x', '/search'] }), true)
  assert.equal(match({ uri: ['/x'] }), false)
  assert.equal(match({ rule: ['920230'] }), false)
  assert.equal(match({ rule: ['942100'], host: ['other'] }), false)
})

test('matchCandidate maps the action to blocked and unblocked requests', () => {
  assert.equal(match({ action: ['Blocked'] }), true)
  assert.equal(match({ action: ['Matched'] }), true)
  assert.equal(match({ action: ['Detected'] }), true)
  assert.equal(match({ action: ['Allowed'] }), false)
  const allBlocked = { ...candidate, blockedRequests: 10 }
  assert.equal(match({ action: ['Matched'] }, null, allBlocked), false)
  assert.equal(match({ action: ['Matched', 'Blocked'] }, null, allBlocked), true)
  const noneBlocked = { ...candidate, blockedRequests: 0 }
  assert.equal(match({ action: ['Blocked'] }, null, noneBlocked), false)
})

test('matchCandidate keeps a candidate with a bucket in the rounded range', () => {
  assert.equal(match({}, { from: 121, to: 129 }), true)
  assert.equal(match({}, { from: 130, to: 150 }), false)
  assert.equal(match({}, { from: 155, to: 170 }), true)
})

test('matchCandidate does not hide candidates of a file without the lists', () => {
  const old = { ruleId: '942100', gateway: 'g', policy: 'p', ipList: ['1.2.3.4'] }
  assert.equal(match({ host: ['h'], uri: ['/'] }, { from: 0, to: 10 }, old), true)
})

test('a top list ignores the filter of its own dimension but keeps the others and the time range', () => {
  const { tops, kpis } = aggregate(model, {
    filters: { rule: ['942100'], ip: ['ipA'] },
    time: null,
  })
  assert.deepEqual(
    tops.rule.map((e) => [e.value, e.count]),
    [
      ['942100', 2],
      ['920230', 1],
    ],
  )
  assert.deepEqual(
    tops.ip.map((e) => [e.value, e.count]),
    [
      ['ipB', 5],
      ['ipA', 2],
    ],
  )
  assert.deepEqual(
    tops.host.map((e) => [e.value, e.count]),
    [['h', 2]],
  )
  assert.deepEqual(kpis, { events: 2, blocked: 2, matched: 0, detected: 0, ips: 1, rules: 1 })

  const timed = aggregate(model, { filters: { rule: ['942100'] }, time: { from: 120, to: 140 } })
  assert.deepEqual(
    timed.tops.rule.map((e) => [e.value, e.count]),
    [['920230', 1]],
  )
})
