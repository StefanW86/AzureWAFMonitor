import { ActionBadge } from '#app/ActionBadge.js'
import { BlockReasonBox } from '#app/BlockReasonBox.js'
import { blockReason } from '#app/blockReason.js'
import { Dialog } from '#app/Dialog.js'
import { uriPath } from '#app/filter.js'
import { formatMatchVariable, formatScore, formatTime } from '#app/format.js'
import { html } from '#app/html.js'
import { eventsByTx } from '#app/model.js'

const matched = (event) => (event.matchVar ? `${formatMatchVariable(event)} = ${event.value}` : '–')

function scoreLabel(events) {
  const scored = events.filter((event) => event.score != null)
  const blocking = scored.find((event) => event.action === 'Blocked')
  const event = blocking ?? scored[0]
  return (
    event && {
      text: `Anomaly Score ${event.score} · ${blocking ? 'blockiert' : 'nicht blockiert'}`,
      blocked: !!blocking,
    }
  )
}

export function RequestDetail({ model, state, actions }) {
  const events = eventsByTx.get(state.tx) ?? []
  if (!state.tx || events.length === 0) return null
  const [first] = events
  const score = scoreLabel(events)
  const reason = blockReason(events)
  const triggers = new Set(reason?.triggers)
  const filterAndClose = (dim, value) => {
    actions.addFilter(dim, value)
    actions.closeDialog()
  }
  const scores = new Map(model.candidates.map((candidate) => [candidate.id, candidate.score]))

  return html`
    <${Dialog} title=${`Request ${state.tx}`} width="980px" onClose=${actions.closeDialog}>
      <div class="rd-badges">
        ${score && html`<span class=${`badge ${score.blocked ? 'badge-blocked' : 'badge-neutral'}`}>${score.text}</span>`}
        ${!score && html`<${ActionBadge} action=${first.action} />`}
        <span class="badge badge-neutral">Policy ${first.policy}</span>
        <span class="badge badge-neutral">Gateway ${first.gateway}</span>
        <span class="rd-meta">${events.length} Regel-Events · ${formatTime(first.t, state.tz)}</span>
      </div>
      <dl class="rd-facts">
        <dt>Client-IP</dt>
        <dd>
          <button type="button" class="link-button mono" onClick=${() => filterAndClose('ip', first.ip)}>
            ${first.ip}
          </button>
        </dd>
        <dt>Host</dt>
        <dd>
          <button type="button" class="link-button mono" onClick=${() => filterAndClose('host', first.host)}>
            ${first.host}
          </button>
        </dd>
        <dt>URI</dt>
        <dd>
          <button type="button" class="link-button mono" onClick=${() => filterAndClose('uri', uriPath(first.uri))}>
            ${first.uri}
          </button>
        </dd>
      </dl>
      ${reason && html`<${BlockReasonBox} reason=${reason} truncated=${model.meta.truncated} />`}
      <table class="events-table">
        <thead>
          <tr><th>Aktion</th><th>Regel</th><th>Gruppe</th><th>Gematchte Variable</th><th>Meldung</th><th>FP-Kandidat</th></tr>
        </thead>
        <tbody>
          ${events.map(
            (event, index) => html`
              <tr key=${index} class=${triggers.has(event) ? 'rd-trigger' : undefined}>
                <td>
                  <${ActionBadge} action=${event.action} />
                  ${triggers.has(event) && html`<div class="rd-trigger-label">Auslöser</div>`}
                </td>
                <td class="mono">${event.ruleId}</td>
                <td>${event.ruleGroup}</td>
                <td class="mono">${matched(event)}</td>
                <td>${event.message}</td>
                <td>
                  ${
                    event.candidateId
                      ? html`<button type="button" class="link-button" onClick=${() => actions.openCandidate(event.candidateId)}>
                          ${formatScore(scores.get(event.candidateId))} · öffnen
                        </button>`
                      : '–'
                  }
                </td>
              </tr>
            `,
          )}
        </tbody>
      </table>
      <footer class="rd-footer">
        <button type="button" class="button" onClick=${actions.closeDialog}>Schließen</button>
      </footer>
    <//>
  `
}
