export const PAGE_SIZES = [20, 50, 100, 500]

/** One page of rows; a page past the end shows the last page. Positions count from 1. */
export function paginate(rows, page, size) {
  const total = rows.length
  const pages = Math.ceil(total / size)
  const current = Math.max(1, Math.min(page, pages))
  const start = (current - 1) * size
  const shown = rows.slice(start, start + size)
  return {
    rows: shown,
    page: current,
    pages,
    first: shown.length ? start + 1 : 0,
    last: start + shown.length,
    total,
  }
}

/** The stored page size if it is one of PAGE_SIZES, else the first one (also when storage is blocked). */
// storage returns the Storage: reading localStorage itself throws when storage is blocked.
export function loadPageSize(storage, key) {
  try {
    const size = Number(storage().getItem(key))
    return PAGE_SIZES.includes(size) ? size : PAGE_SIZES[0]
  } catch {
    return PAGE_SIZES[0]
  }
}

export function savePageSize(storage, key, size) {
  try {
    storage().setItem(key, String(size))
  } catch {
    // Storage may be blocked; the size then lasts until the page is reloaded.
  }
}
