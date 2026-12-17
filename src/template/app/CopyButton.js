import { useEffect, useState } from 'preact/hooks'
import { html } from '#app/html.js'

/** Copies `text` to the clipboard and shows the result for 2 s instead of the label. */
export function CopyButton({ text, label }) {
  const [feedback, setFeedback] = useState(null)
  useEffect(() => {
    if (!feedback) return
    const timer = setTimeout(() => setFeedback(null), 2000)
    return () => clearTimeout(timer)
  }, [feedback])

  const copy = async () => {
    try {
      await navigator.clipboard.writeText(text)
      setFeedback('Kopiert')
    } catch {
      setFeedback('Kopieren nicht möglich – Text markieren')
    }
  }
  return html`<span aria-live="polite" class="copy-feedback"><button type="button" class="button primary" onClick=${copy}>${feedback ?? label}</button></span>`
}
