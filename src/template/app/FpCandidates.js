import { useState } from 'preact/hooks'
import { FpDialog } from '#app/FpDialog.js'
import { matchCandidate } from '#app/filter.js'
import { formatNumber } from '#app/format.js'
import { html } from '#app/html.js'
import { Pager, usePager } from '#app/Pager.js'
import { ScoreBadge } from '#app/ScoreBadge.js'
import { SearchForm } from '#app/SearchForm.js'
import { SelectionDialog } from '#app/SelectionDialog.js'
import { searchCandidates } from '#app/search.js'
import { loadSelection, saveSelection, selectionKey } from '#app/selection.js'

function solutionLabel({ level, solution }) {
  if (level === 'niedrig') return 'Wahrscheinlich Angriff'
  if (solution.kind === 'alternatives') return 'Nicht exkludierbar'
  const operator = /selector_match_operator\s*=\s*"(\w+)"/.exec(solution.hcl)?.[1]
  return !operator || operator === 'Equals' ? 'Exclusion' : operator
}

export function FpCandidates({ model, state, actions }) {
  const { candidates, meta } = model
  const key = selectionKey(meta)
  const [selection, setSelection] = useState(() => loadSelection(key, candidates))
  const [blockOpen, setBlockOpen] = useState(false)
  const update = (next) => {
    saveSelection(key, next)
    setSelection(next)
  }
  const toggle = (candidate, alternative = 0) => {
    const { [candidate.id]: removed, ...rest } = selection
    update(
      removed !== undefined
        ? rest
        : {
            ...rest,
            [candidate.id]: candidate.solution.kind === 'alternatives' ? alternative : null,
          },
    )
  }
  const choose = (candidate, alternative) =>
    Object.hasOwn(selection, candidate.id) && update({ ...selection, [candidate.id]: alternative })

  const [query, setQuery] = useState('')
  const hits = searchCandidates(
    candidates.filter((c) => matchCandidate(c, state.filters, state.time, meta.stepMinutes)),
    query,
  ).sort((a, b) => b.score - a.score)
  const pager = usePager(hits, 'waf.pageSize.candidates', [state.filters, state.time, query])
  const open = candidates.find((c) => c.id === state.cand)
  const count = Object.keys(selection).length

  return html`
    <section class="panel" aria-label="FP-Kandidaten">
      <div class="panel-head">
        <div>
          <h2>FP-Kandidaten</h2>
          <p class="muted">
            ${state.time ? 'Nur Kandidaten mit Treffern im Zeitraum. ' : ''}Kennzahlen beziehen sich auf den gesamten Zeitraum.
          </p>
        </div>
        <button type="button" class="button primary" disabled=${count === 0} onClick=${() => setBlockOpen(true)}>
          ${count} ausgewählt · Terraform-Block anzeigen
        </button>
      </div>
      <${SearchForm}
        id="candidate-query"
        label="Kandidaten durchsuchen"
        placeholder="Regel, Gruppe, Match-Variable, Selector, Policy, Beispielwert, URI, Host oder IP"
        onSearch=${setQuery}
      />
      ${
        hits.length === 0
          ? html`<div class="no-match">Keine FP-Kandidaten für diese Filter</div>`
          : html`
            <table class="candidates" tabindex="-1" data-focus-fallback>
              <thead>
                <tr>
                  <th></th><th>Score</th><th>Regel</th><th>Variable</th>
                  <th class="num">Requests</th><th class="num">IPs</th><th class="num">URIs</th>
                  <th>Policy</th><th>Lösung</th>
                </tr>
              </thead>
              <tbody>
                ${pager.rows.map(
                  (c) => html`
                    <tr
                      key=${c.id}
                      tabindex="0"
                      onClick=${() => actions.openCandidate(c.id)}
                      onKeyDown=${(event) =>
                        event.target === event.currentTarget &&
                        event.key === 'Enter' &&
                        actions.openCandidate(c.id)}
                    >
                      <td>
                        <input
                          type="checkbox"
                          aria-label=${`${c.ruleId} ${c.selectorKey} auswählen`}
                          checked=${Object.hasOwn(selection, c.id)}
                          onClick=${(event) => event.stopPropagation()}
                          onChange=${() => toggle(c)}
                        />
                      </td>
                      <td><${ScoreBadge} candidate=${c} /></td>
                      <td><span class="mono">${c.ruleId}</span><div class="muted">${c.ruleGroup}</div></td>
                      <td>
                        <span class="mono">${c.matchVar} : ${c.selectorKey}</span>
                        ${c.selectors > 1 && html`<div class="muted">${c.selectors} Varianten</div>`}
                      </td>
                      <td class="num">${formatNumber(c.requests)}</td>
                      <td class="num">${formatNumber(c.ips)}</td>
                      <td class="num">${formatNumber(c.uris)}</td>
                      <td>${c.policy}</td>
                      <td>${solutionLabel(c)}</td>
                    </tr>
                  `,
                )}
              </tbody>
            </table>
            <${Pager} pager=${pager} label="Seiten FP-Kandidaten" />
          `
      }
    </section>
    ${
      open &&
      html`<${FpDialog}
        key=${open.id}
        candidate=${open}
        meta=${meta}
        selection=${selection}
        onToggle=${(alternative) => toggle(open, alternative)}
        onChoose=${(alternative) => choose(open, alternative)}
        actions=${actions}
      />`
    }
    ${
      blockOpen &&
      html`<${SelectionDialog}
        candidates=${candidates}
        selection=${selection}
        generatedAt=${meta.generatedAt}
        onRemove=${toggle}
        onClear=${() => {
          update({})
          setBlockOpen(false)
        }}
        onClose=${() => setBlockOpen(false)}
      />`
    }
  `
}
