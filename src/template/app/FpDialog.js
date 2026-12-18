import { useState } from 'preact/hooks'
import { CopyButton } from '#app/CopyButton.js'
import { Dialog } from '#app/Dialog.js'
import { formatNumber } from '#app/format.js'
import { html } from '#app/html.js'
import { ScoreBadge } from '#app/ScoreBadge.js'

const verdicts = {
  hoch: 'wahrscheinlich False Positive',
  mittel: 'unklar',
  niedrig: 'wahrscheinlich Angriff',
}

function Factors({ factors }) {
  return html`
    <section class="box">
      <h3>Warum dieser Score?</h3>
      <ul class="factors">
        ${factors.map(
          ({ label, strength }) => html`
            <li>
              <span>${label}</span>
              <span class=${strength === 'schwach' ? 'factor-weak' : 'factor-strong'}>
                ${strength === 'schwach' ? 'schwach' : `+ ${strength}`}
              </span>
            </li>
          `,
        )}
      </ul>
    </section>
  `
}

function Samples({ candidate, fullValues }) {
  return html`
    <section class="box">
      <h3>Beispielwerte</h3>
      <ul class="samples mono">
        ${candidate.sampleValues.map((value) => html`<li>${value}</li>`)}
      </ul>
      ${!fullValues && html`<p class="hint">Gekürzt auf 40 Zeichen (Skript ohne -IncludeFullValues)</p>`}
      <ul class="samples mono">
        ${candidate.sampleUris.map((uri) => html`<li>${uri}</li>`)}
      </ul>
    </section>
  `
}

/** `selection` is the stored selection; the radio choice also lives in it while the candidate is selected. */
export function FpDialog({ candidate, meta, selection, onToggle, onChoose, actions }) {
  const { solution } = candidate
  const selected = Object.hasOwn(selection, candidate.id)
  const [chosen, setChosen] = useState(selection[candidate.id] ?? 0)
  const hcl = solution.kind === 'exclusion' ? solution.hcl : solution.alternatives[chosen].hcl
  const choose = (index) => {
    setChosen(index)
    onChoose(index)
  }

  return html`
    <${Dialog}
      title=${`${candidate.policy} · ${candidate.ruleSetType} ${candidate.ruleSetVersion}`}
      onClose=${actions.closeDialog}
      width="920px"
    >
      <div class="fp-head">
        <div>
          <span class="mono">${candidate.ruleId}</span> · ${candidate.ruleGroup} ·
          <span class="mono">${candidate.matchVar} : ${candidate.selectorKey}</span>
        </div>
        <div>
          <${ScoreBadge} candidate=${candidate} /> ${verdicts[candidate.level]}
        </div>
        <div class="muted">
          ${candidate.events} Events · ${candidate.requests} Requests
          ${
            candidate.blockedRequests > 0 &&
            html`<span class="fp-blocked">Beteiligt an ${formatNumber(candidate.blockedRequests)} blockierten Requests</span>`
          }
        </div>
      </div>
      <div class="fp-boxes">
        <${Factors} factors=${candidate.factors} />
        <${Samples} candidate=${candidate} fullValues=${meta.fullValues} />
      </div>
      <button
        type="button"
        class="link-button"
        onClick=${() => actions.filterAndClose({ rule: candidate.ruleId, policy: candidate.policy })}
      >
        Alle ${candidate.events} Events im Dashboard filtern →
      </button>
      ${
        solution.kind === 'exclusion'
          ? html`
            <h3>Vorschlag: Exclusion (Terraform)</h3>
            ${solution.reason && html`<p>${solution.reason}</p>`}
          `
          : html`
            <div class="note-warn" role="note">
              <strong>Nicht per Exclusion lösbar.</strong> ${solution.reason}
            </div>
            <div role="radiogroup" aria-label="Alternativen" class="alternatives">
              ${solution.alternatives.map(
                (alt, index) => html`
                  <label class=${`alternative${index === chosen ? ' chosen' : ''}`}>
                    <input
                      type="radio"
                      name="alternative"
                      checked=${index === chosen}
                      onChange=${() => choose(index)}
                    />
                    <span><strong>${alt.title}</strong><br />${alt.description}</span>
                  </label>
                `,
              )}
            </div>
          `
      }
      <pre class="code">${hcl}</pre>
      <footer class="dialog-footer">
        <label>
          <input type="checkbox" checked=${selected} onChange=${() => onToggle(chosen)} />
          Für den Sammel-Block auswählen
        </label>
        <span class="spacer"></span>
        <button type="button" class="button" onClick=${actions.closeDialog}>Schließen</button>
        <${CopyButton} text=${hcl} label="Snippet kopieren" />
      </footer>
    <//>
  `
}
