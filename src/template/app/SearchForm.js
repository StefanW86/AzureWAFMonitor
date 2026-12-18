import { useState } from 'preact/hooks'
import { html } from '#app/html.js'

/** Search field with button; the query applies on submit (Enter or button). */
export function SearchForm({ id, label, placeholder, onSearch }) {
  const [text, setText] = useState('')
  return html`
    <form
      class="events-form"
      onSubmit=${(event) => {
        event.preventDefault()
        onSearch(text)
      }}
    >
      <label class="visually-hidden" for=${id}>${label}</label>
      <input
        id=${id}
        type="search"
        placeholder=${placeholder}
        value=${text}
        onInput=${(event) => setText(event.target.value)}
      />
      <button type="submit" class="button">Suchen</button>
    </form>
  `
}
