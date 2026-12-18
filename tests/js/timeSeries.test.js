import assert from 'node:assert/strict'
import { test } from 'node:test'
import { fillSeries, selectionRange } from '#app/timeSeries.js'

const iso = (minute) => new Date(minute * 60000).toISOString()

test('fillSeries adds empty buckets for gaps and the range edges', () => {
  // Range 100..200 in steps of 30: buckets 90, 120, 150, 180 (from is rounded down to the step).
  const series = [
    { t: 120, byAction: { Blocked: 2 } },
    { t: 180, byAction: { Matched: 1 } },
  ]
  const dense = fillSeries(series, iso(100), iso(200), 30)
  assert.deepEqual(
    dense.map((bucket) => bucket.t),
    [90, 120, 150, 180],
  )
  assert.deepEqual(dense[0].byAction, {})
  assert.deepEqual(dense[1].byAction, { Blocked: 2 })
  assert.deepEqual(dense[2].byAction, {})
  assert.deepEqual(dense[3].byAction, { Matched: 1 })
})

test('fillSeries keeps a bucket that starts exactly at the end out of the axis', () => {
  const dense = fillSeries([], iso(120), iso(180), 30)
  assert.deepEqual(
    dense.map((bucket) => bucket.t),
    [120, 150],
  )
})

test('selectionRange maps a range inside a gap to the buckets it covers', () => {
  const dense = fillSeries([], iso(120), iso(300), 30) // 120,150,180,210,240,270
  assert.deepEqual(selectionRange(dense, 30, { from: 150, to: 210 }), { from: 1, to: 2 })
  assert.deepEqual(selectionRange(dense, 30, { from: 155, to: 160 }), { from: 1, to: 1 })
  assert.equal(selectionRange(dense, 30, { from: 300, to: 330 }), null)
  assert.equal(selectionRange(dense, 30, null), null)
})
