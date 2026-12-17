import { useState } from 'preact/hooks'
import { CopyButton } from '#app/CopyButton.js'
import { Dialog } from '#app/Dialog.js'
import { html } from '#app/html.js'
import { ScoreBadge } from '#app/ScoreBadge.js'
import { buildPolicyBlock } from '#app/selection.js'

export function SelectionDialog({
  candidates,
  selection,
  generatedAt,
  onRemove,
  onClear,
  onClose,
}) {
  const chosen = candidates.filter((c) => Object.hasOwn(selection, c.id))
  const policies = [...new Set(chosen.map((c) => c.policy))]
  const [tab, setTab] = useState(null)
  const policy = policies.includes(tab) ? tab : policies[0]
  const block = buildPolicyBlock(candidates, selection, policy, generatedAt)

  return html`
    <${Dialog} title="Terraform-Block" onClose=${onClose} width="1080px">
      ${
        policy === undefined
          ? html`<p class="muted">Keine Kandidaten ausgewählt.</p>`
          : html`
            <div class="selection">
              <div>
                <div class="segmented" role="tablist">
                  ${policies.map(
                    (name) => html`
                      <button
                        type="button"
                        role="tab"
                        aria-selected=${name === policy}
                        onClick=${() => setTab(name)}
                      >
                        ${name} (${chosen.filter((c) => c.policy === name).length})
                      </button>
                    `,
                  )}
                </div>
                <ul class="selected-list">
                  ${chosen
                    .filter((c) => c.policy === policy)
                    .map(
                      (c) => html`
                        <li>
                          <span>
                            <span class="mono">${c.ruleId}</span> · ${c.matchVar} : ${c.selectorKey}<br />
                            <${ScoreBadge} candidate=${c} />
                          </span>
                          <button
                            type="button"
                            class="dialog-close"
                            aria-label=${`${c.ruleId} ${c.selectorKey} entfernen`}
                            onClick=${() => onRemove(c)}
                          >
                            ×
                          </button>
                        </li>
                      `,
                    )}
                </ul>
                <p class="hint">
                  Einfügen in <code>managed_rules</code> der Ressource${' '}
                  <code>azurerm_web_application_firewall_policy</code> für ${policy}.
                </p>
              </div>
              <pre class="code" aria-label="Terraform-Block">${block}</pre>
            </div>
          `
      }
      <footer class="dialog-footer">
        <button type="button" class="button" onClick=${onClear}>Auswahl leeren</button>
        <span class="spacer"></span>
        <button type="button" class="button" onClick=${onClose}>Schließen</button>
        ${policy !== undefined && html`<${CopyButton} text=${block} label="Block kopieren" />`}
      </footer>
    <//>
  `
}
