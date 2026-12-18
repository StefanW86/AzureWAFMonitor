import { useEffect, useState } from 'preact/hooks'

/** Returns null for invalid percent-encoding instead of throwing. */
function decode(text) {
  try {
    return decodeURIComponent(text)
  } catch {
    return null
  }
}

function parseFilters(text, dims) {
  const filters = {}
  for (const part of text.split(',')) {
    const separator = part.indexOf(':')
    const dim = part.slice(0, separator)
    const value = decode(part.slice(separator + 1))
    if (value === null || !Object.hasOwn(dims, dim) || !dims[dim].includes(value)) continue
    filters[dim] ??= []
    if (!filters[dim].includes(value)) filters[dim].push(value)
  }
  return filters
}

function parseTime(text) {
  const match = /^(\d+)-(\d+)$/.exec(text ?? '')
  return match && Number(match[1]) < Number(match[2])
    ? { from: Number(match[1]), to: Number(match[2]) }
    : null
}

/** Reads #f=dim:value,…&t=<from>-<to>&tz=local&cand=<id>&tx=<id>; invalid parts are ignored. */
export function parseHash(hash, dims) {
  const params = Object.fromEntries(
    hash
      .replace(/^#/, '')
      .split('&')
      .map((part) => [part.split('=')[0], part.slice(part.indexOf('=') + 1)]),
  )
  const state = {
    filters: params.f ? parseFilters(params.f, dims) : {},
    time: parseTime(params.t),
    tz: params.tz === 'local' ? 'local' : 'utc',
  }
  for (const key of ['cand', 'tx']) {
    const value = params[key] && decode(params[key])
    if (value) state[key] = value
  }
  return state
}

export function formatHash({ filters, time, tz, cand, tx }) {
  const parts = []
  const filterParts = Object.entries(filters).flatMap(([dim, values]) =>
    values.map((value) => `${dim}:${encodeURIComponent(value)}`),
  )
  if (filterParts.length) parts.push(['f', filterParts.join(',')])
  if (time) parts.push(['t', `${time.from}-${time.to}`])
  if (tz === 'local') parts.push(['tz', 'local'])
  if (cand) parts.push(['cand', encodeURIComponent(cand)])
  if (tx) parts.push(['tx', encodeURIComponent(tx)])
  return parts.length ? `#${parts.map(([key, value]) => `${key}=${value}`).join('&')}` : ''
}

const without = (filters, dim, value) => {
  const rest = (filters[dim] ?? []).filter((v) => v !== value)
  const { [dim]: _removed, ...others } = filters
  return rest.length ? { ...others, [dim]: rest } : others
}

/** The URL hash is the only filter state; setters rewrite it with replaceState and rerender. */
export function useHashState(dims) {
  const [hash, setHash] = useState(location.hash)
  useEffect(() => {
    const onChange = () => setHash(location.hash)
    addEventListener('hashchange', onChange)
    return () => removeEventListener('hashchange', onChange)
  }, [])

  const state = parseHash(hash, dims)
  // `change` is an object or a function of the live state: two actions in one event handler
  // must not overwrite each other, and the rendered state may be stale by then.
  const update = (change) => {
    const current = parseHash(location.hash, dims)
    const next = formatHash({
      ...current,
      ...(typeof change === 'function' ? change(current) : change),
    })
    history.replaceState(null, '', location.pathname + location.search + next)
    setHash(next)
  }
  const actions = {
    addFilter: (dim, value) =>
      update(({ filters }) =>
        filters[dim]?.includes(value)
          ? {}
          : { filters: { ...filters, [dim]: [...(filters[dim] ?? []), value] } },
      ),
    removeFilter: (dim, value) =>
      update(({ filters }) => ({ filters: without(filters, dim, value) })),
    /** Sets the given filters ({dim: value}) in one step and closes the dialog. */
    filterAndClose: (values) =>
      update(({ filters }) => ({
        filters: {
          ...filters,
          ...Object.fromEntries(Object.entries(values).map(([dim, value]) => [dim, [value]])),
        },
        cand: undefined,
        tx: undefined,
      })),
    resetFilters: () => update({ filters: {}, time: null }),
    /** time is {from, to} in epoch minutes or null. */
    setTimeRange: (time) => update({ time }),
    setTz: (tz) => update({ tz }),
    openCandidate: (cand) => update({ cand, tx: undefined }),
    openRequest: (tx) => update({ tx, cand: undefined }),
    closeDialog: () => update({ cand: undefined, tx: undefined }),
  }
  return [state, actions]
}
