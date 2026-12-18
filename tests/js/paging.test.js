import assert from 'node:assert/strict'
import { test } from 'node:test'
import { loadPageSize, paginate, savePageSize } from '#app/paging.js'

const rows = Array.from({ length: 46 }, (_, i) => i + 1)

test('the third page of 46 rows by 20 holds rows 41 to 46', () => {
  assert.deepEqual(paginate(rows, 3, 20), {
    rows: [41, 42, 43, 44, 45, 46],
    page: 3,
    pages: 3,
    first: 41,
    last: 46,
    total: 46,
  })
})

test('a page past the end shows the last page', () => {
  const view = paginate(rows, 9, 20)
  assert.equal(view.page, 3)
  assert.equal(view.first, 41)
})

test('no rows give no pages', () => {
  assert.deepEqual(paginate([], 1, 20), {
    rows: [],
    page: 1,
    pages: 0,
    first: 0,
    last: 0,
    total: 0,
  })
})

test('a stored page size is used only if it is one of the offered sizes', () => {
  const storage = (value) => ({ getItem: (key) => (key === 'k' ? value : null) })
  assert.equal(loadPageSize(storage('50'), 'k'), 50)
  assert.equal(loadPageSize(storage('500'), 'k'), 500)
  assert.equal(loadPageSize(storage('7'), 'k'), 20)
  assert.equal(loadPageSize(storage('abc'), 'k'), 20)
  assert.equal(loadPageSize(storage(null), 'k'), 20)
})

test('blocked storage falls back to 20 and saving does not throw', () => {
  const blocked = {
    getItem: () => {
      throw new Error('SecurityError')
    },
    setItem: () => {
      throw new Error('SecurityError')
    },
  }
  assert.equal(loadPageSize(blocked, 'k'), 20)
  assert.doesNotThrow(() => savePageSize(blocked, 'k', 50))
})

test('a saved page size is stored as text', () => {
  const stored = new Map()
  savePageSize({ setItem: (key, value) => stored.set(key, value) }, 'k', 50)
  assert.equal(stored.get('k'), '50')
})