import { formatMatchVariable } from '#app/format.js'
import { html } from '#app/html.js'

/** "Warum blockiert?" for the result of blockReason. */
export function BlockReasonBox({ reason, truncated }) {
  const { rule, triggers } = reason
  return html`
    <section class="block-reason" aria-labelledby="block-reason-title">
      <h3 id="block-reason-title">Warum blockiert?</h3>
      ${
        rule.score == null
          ? html`<p>
              Regel <span class="mono">${rule.ruleId}</span> ${rule.ruleGroup} hat den Request direkt geblockt: <span class="mono">${formatMatchVariable(rule)}</span>
            </p>`
          : html`
              <p>
                Regel <span class="mono">${rule.ruleId}</span> (Auswertung) hat geblockt: Anomaly Score <strong>${rule.score}</strong> ≥ Schwelle (typischerweise 5). Ausgelöst durch:
              </p>
              <div class="block-reason-triggers">
                ${triggers.map(
                  (event, index) => html`
                    <span key=${`r${index}`} class="mono">${event.ruleId}</span>
                    <span key=${`g${index}`}>${event.ruleGroup}</span>
                    <span key=${`v${index}`} class="mono">${formatMatchVariable(event)}</span>
                  `,
                )}
              </div>
              <p class="block-reason-note">
                Damit der Request durchgeht, muss der Score unter die Schwelle fallen, meist durch
                Exclusions für die Auslöser.
              </p>
            `
      }
      ${truncated && html`<p class="block-reason-note">Eventliste gekürzt: Auslöser können fehlen.</p>`}
    </section>
  `
}
