import assert from 'node:assert/strict'
import { test } from 'node:test'
import { buildPolicyBlock, loadSelection, saveSelection } from '#app/selection.js'

const candidates = [
  { id: 'c1', policy: 'P', solution: { kind: 'exclusion', hcl: 'A', alternatives: [] } },
  {
    id: 'c3',
    policy: 'P',
    solution: {
      kind: 'alternatives',
      hcl: '',
      alternatives: [
        { title: 'x', hcl: 'B0' },
        { title: 'y', hcl: 'B' },
      ],
    },
  },
  { id: 'c5', policy: 'Q', solution: { kind: 'exclusion', hcl: 'Z', alternatives: [] } },
]

test('the block merges exclusions and the chosen alternatives of one policy', () => {
  const block = buildPolicyBlock(candidates, { c1: null, c3: 1 }, 'P', '2026-12-17T11:56:01Z')
  assert.equal(
    block,
    '# P · 1 Exclusions · erzeugt 17.12.2026\nA\n\n# Alternativen (nicht exkludierbare Treffer)\nB',
  )
})

test('selected candidates of another policy stay out of the block', () => {
  const block = buildPolicyBlock(candidates, { c1: null, c5: null }, 'P', '2026-12-17T11:56:01Z')
  assert.equal(block, '# P · 1 Exclusions · erzeugt 17.12.2026\nA')
})

test('several exclusions are separated by a blank line', () => {
  const two = [
    ...candidates,
    { ...candidates[0], id: 'c6', solution: { kind: 'exclusion', hcl: 'A2' } },
  ]
  const block = buildPolicyBlock(two, { c1: null, c6: null }, 'P', '2026-12-17T11:56:01Z')
  assert.equal(block, '# P · 2 Exclusions · erzeugt 17.12.2026\nA\n\nA2')
})

test('identical HCL of one policy is printed once and counted once', () => {
  const twoGateways = [
    ...candidates,
    { ...candidates[0], id: 'c7' },
    { ...candidates[1], id: 'c8' },
  ]
  const block = buildPolicyBlock(
    twoGateways,
    { c1: null, c7: null, c3: 0, c8: 0 },
    'P',
    '2026-12-17T11:56:01Z',
  )
  assert.equal(
    block,
    '# P · 1 Exclusions · erzeugt 17.12.2026\nA\n\n# Alternativen (nicht exkludierbare Treffer)\nB0',
  )
})

test('only alternatives: the header comment is not followed by a blank line', () => {
  const block = buildPolicyBlock(candidates, { c3: 1 }, 'P', '2026-12-17T11:56:01Z')
  assert.equal(
    block,
    '# P · 0 Exclusions · erzeugt 17.12.2026\n# Alternativen (nicht exkludierbare Treffer)\nB',
  )
})

test('a stored selection survives loading and drops unknown candidates', () => {
  const store = new Map()
  globalThis.localStorage = {
    getItem: (key) => store.get(key) ?? null,
    setItem: (key, value) => store.set(key, value),
  }
  saveSelection('k', { c1: null, c3: 1, gone: null })
  assert.deepEqual(loadSelection('k', candidates), { c1: null, c3: 1 })
  assert.deepEqual(loadSelection('other', candidates), {})
})
