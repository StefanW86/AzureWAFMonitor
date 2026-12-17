import assert from 'node:assert/strict'
import { test } from 'node:test'
import { formatHash, parseHash } from '#app/hashState.js'

const dims = { rule: ['942100'], ip: ['1.2.3.4'], uri: ['/a,b'] }

test('parseHash ignores unknown dimensions, unknown values and a broken time', () => {
  assert.deepEqual(parseHash('#f=rule:942100,foo:1,ip:9.9.9.9&t=abc&tz=local', dims), {
    filters: { rule: ['942100'] },
    time: null,
    tz: 'local',
  })
})

test('parseHash reads time and dialog parts', () => {
  assert.deepEqual(parseHash('#t=100-130&cand=c3', dims), {
    filters: {},
    time: { from: 100, to: 130 },
    tz: 'utc',
    cand: 'c3',
  })
})

test('formatHash produces a hash that parseHash reads back', () => {
  const state = {
    filters: { rule: ['942100'], ip: ['1.2.3.4'], uri: ['/a,b'] },
    time: { from: 100, to: 130 },
    tz: 'local',
    tx: 'abc',
  }
  assert.equal(parseHash(formatHash(state), dims).filters.uri[0], '/a,b')
  assert.deepEqual(parseHash(formatHash(state), dims), state)
})

test('formatHash is empty for the default state', () => {
  assert.equal(formatHash({ filters: {}, time: null, tz: 'utc' }), '')
})

test('parseHash drops parts with invalid percent-encoding and keeps valid ones', () => {
  assert.deepEqual(parseHash('#f=rule:%E0%A4%A,ip:1.2.3.4&cand=%E0%A4%A&tx=t1', dims), {
    filters: { ip: ['1.2.3.4'] },
    time: null,
    tz: 'utc',
    tx: 't1',
  })
})
