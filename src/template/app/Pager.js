import { useState } from 'preact/hooks'
import { formatNumber } from '#app/format.js'
import { html } from '#app/html.js'
import { loadPageSize, PAGE_SIZES, paginate, savePageSize } from '#app/paging.js'

/**
 * Pages `rows` with a page size stored under `storageKey`. Any change of `resetOn`
 * (filters, time range, search) or of the size returns to page 1.
 */
const storage = () => localStorage

export function usePager(rows, storageKey, resetOn) {
  const [size, setSize] = useState(() => loadPageSize(storage, storageKey))
  const signature = JSON.stringify([resetOn, size])
  const [position, setPosition] = useState({ page: 1, signature })
  const page = position.signature === signature ? position.page : 1
  const view = paginate(rows, page, size)
  return {
    ...view,
    size,
    setPage: (next) => setPosition({ page: next, signature }),
    setSize: (next) => {
      savePageSize(storage, storageKey, next)
      setSize(next)
    },
  }
}

const icons = {
  first: 'M17 18l-6-6 6-6M7 6v12',
  previous: 'M15 18l-6-6 6-6',
  next: 'M9 6l6 6-6 6',
  last: 'M7 6l6 6-6 6M17 6v12',
}

function PageButton({ label, icon, disabled, onClick }) {
  return html`
    <button type="button" class="pager-button" aria-label=${label} disabled=${disabled} onClick=${onClick}>
      <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true">
        <path d=${icon} />
      </svg>
    </button>
  `
}

/** Page size, position and navigation under a table; hidden without rows. */
export function Pager({ pager, label }) {
  const { page, pages, first, last, total, size, setPage, setSize } = pager
  if (total === 0) return null
  return html`
    <nav class="pager" aria-label=${label}>
      <label class="pager-size">
        Zeilen pro Seite
        <select value=${String(size)} onChange=${(event) => setSize(Number(event.target.value))}>
          ${PAGE_SIZES.map((option) => html`<option value=${String(option)}>${option}</option>`)}
        </select>
      </label>
      <span>Zeige ${formatNumber(first)}–${formatNumber(last)} von ${formatNumber(total)}</span>
      <div class="pager-nav">
        <${PageButton} label="Erste Seite" icon=${icons.first} disabled=${page === 1} onClick=${() => setPage(1)} />
        <${PageButton} label="Vorherige Seite" icon=${icons.previous} disabled=${page === 1} onClick=${() => setPage(page - 1)} />
        <span class="pager-page">Seite ${page} von ${pages}</span>
        <${PageButton} label="Nächste Seite" icon=${icons.next} disabled=${page === pages} onClick=${() => setPage(page + 1)} />
        <${PageButton} label="Letzte Seite" icon=${icons.last} disabled=${page === pages} onClick=${() => setPage(pages)} />
      </div>
    </nav>
  `
}
