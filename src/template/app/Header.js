import { formatMinute } from '#app/format.js'
import { html } from '#app/html.js'

export function Header({ meta }) {
  const range = `${formatMinute(meta.from, 'utc')} – ${formatMinute(meta.to, 'utc')} UTC`
  return html`
    <header class="header">
      <div class="header-title">
        <svg width="28" height="28" viewBox="0 0 24 24" fill="none" stroke="var(--icon)" stroke-width="1.8" aria-hidden="true">
          <path d="M12 3l8 3v6c0 4.5-3.4 8.3-8 9-4.6-.7-8-4.5-8-9V6l8-3z" />
          <path d="M12 8v5M12 16h.01" />
        </svg>
        <div>
          <h1>WAF Monitor</h1>
          <div class="header-meta">
            Workspace <span class="mono">${meta.workspaceId}</span> · ${range} · erzeugt${' '}
            ${formatMinute(meta.generatedAt, 'utc')}
          </div>
        </div>
      </div>
    </header>
  `
}
