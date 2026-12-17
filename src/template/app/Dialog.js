import { useEffect, useRef } from 'preact/hooks'
import { html } from '#app/html.js'

/** Modal dialog shared by the candidate and request views; Esc, × and a click on the backdrop close it. */
export function Dialog({ title, onClose, width, children }) {
  const ref = useRef()
  useEffect(() => {
    const dialog = ref.current
    const opener = document.activeElement
    dialog.showModal()
    return () => {
      dialog.close()
      opener?.focus?.()
    }
  }, [])

  return html`
    <dialog
      ref=${ref}
      class="dialog"
      style=${{ width }}
      aria-label=${title}
      onCancel=${(event) => {
        event.preventDefault()
        onClose()
      }}
      onClick=${(event) => event.target === ref.current && onClose()}
    >
      <div class="dialog-body">
        <header class="dialog-header">
          <h2>${title}</h2>
          <button type="button" class="dialog-close" aria-label="Schließen" onClick=${onClose}>×</button>
        </header>
        ${children}
      </div>
    </dialog>
  `
}
