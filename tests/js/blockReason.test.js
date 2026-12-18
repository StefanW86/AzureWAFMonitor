import assert from 'node:assert/strict'
import { test } from 'node:test'
import { blockReason } from '#app/blockReason.js'

const event = (ruleId, action, score = null) => ({ ruleId, action, score, tx: 't1' })

test('anomaly scoring names the evaluation rule, the score and the matched rules in order', () => {
  const evaluation = event('949110', 'Blocked', 8)
  const events = [
    event('942100', 'Matched'),
    evaluation,
    event('920230', 'Matched'),
    event('942200', 'Detected'),
  ]
  const reason = blockReason(events)
  assert.equal(reason.rule, evaluation)
  assert.equal(reason.score, 8)
  assert.equal(reason.direct, false)
  assert.deepEqual(
    reason.triggers.map((e) => e.ruleId),
    ['942100', '920230', '942200'],
  )
})

test('a blocked event without score blocked directly and has no triggers', () => {
  const rule = event('941100', 'Blocked')
  const reason = blockReason([rule, event('942100', 'Matched')])
  assert.equal(reason.rule, rule)
  assert.equal(reason.direct, true)
  assert.deepEqual(reason.triggers, [])
})

test('without a blocked event there is no block reason', () => {
  assert.equal(blockReason([event('949110', 'Detected', 8), event('942100', 'Matched')]), null)
  assert.equal(blockReason([]), null)
})
