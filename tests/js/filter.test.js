import assert from 'node:assert/strict'
import { test } from 'node:test'
import { aggregate, matchCandidate, matchEvent } from '#app/filter.js'

// Facts: Blocked/942100/ipA n=2, Matched/942100/ipB n=5, Matched/920230/ipA n=1.
const model = {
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
  assert.equal(events({ from: 101, to: 131 }), 1)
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

test('matchCandidate matches IPs via ipList and ignores other dimensions', () => {
  const candidate = { ruleId: '942100', gateway: 'g', policy: 'p', ipList: ['1.2.3.4'] }
  assert.equal(matchCandidate(candidate, { ip: ['1.2.3.4'] }), true)
  assert.equal(matchCandidate(candidate, { ip: ['9.9.9.9'] }), false)
  assert.equal(matchCandidate(candidate, { host: ['other'] }), true)
  assert.equal(matchCandidate(candidate, { rule: ['920230'] }), false)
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
