import { formatMinute } from '#app/format.js'

/** Key of the stored selection; a new export starts with an empty selection. */
export const selectionKey = ({ workspaceId, generatedAt }) =>
  `waf-sel:${workspaceId}:${generatedAt}`

/** Selection is {candidateId: alternativeIndex | null}; entries for unknown candidates are dropped. */
export function loadSelection(key, candidates) {
  let stored
  try {
    stored = JSON.parse(localStorage.getItem(key)) ?? {}
  } catch {
    return {}
  }
  const known = new Map(candidates.map((candidate) => [candidate.id, candidate]))
  return Object.fromEntries(
    Object.entries(stored).filter(([id, index]) => {
      const alternatives = known.get(id)?.solution.alternatives
      return alternatives && (index === null || alternatives[index] !== undefined)
    }),
  )
}

export function saveSelection(key, selection) {
  try {
    localStorage.setItem(key, JSON.stringify(selection))
  } catch {
    // Storage may be blocked; the selection then lasts until the page is reloaded.
  }
}

/** Terraform text of the selected candidates of one policy; the HCL comes from the model unchanged. */
export function buildPolicyBlock(candidates, selection, policy, generatedAt) {
  const chosen = candidates.filter((c) => c.policy === policy && Object.hasOwn(selection, c.id))
  // One policy on several gateways yields candidates with identical HCL.
  const unique = (texts) => [...new Set(texts)]
  const exclusions = unique(
    chosen.filter((c) => c.solution.kind === 'exclusion').map((c) => c.solution.hcl),
  )
  const alternatives = unique(
    chosen
      .filter((c) => c.solution.kind === 'alternatives')
      .map((c) => c.solution.alternatives[selection[c.id] ?? 0].hcl),
  )
  const date = formatMinute(generatedAt, 'utc').slice(0, 10)
  const header = `# ${policy} · ${exclusions.length} Exclusions · erzeugt ${date}`
  const parts = [exclusions.length ? `${header}\n${exclusions.join('\n\n')}` : header]
  if (alternatives.length) {
    parts.push(`# Alternativen (nicht exkludierbare Treffer)\n${alternatives.join('\n\n')}`)
  }
  return parts.join(exclusions.length ? '\n\n' : '\n')
}
