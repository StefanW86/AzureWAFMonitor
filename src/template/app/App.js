import { Header } from '#app/Header.js'
import { html } from '#app/html.js'
import { model } from '#app/model.js'

export function App() {
  return html`
    <div class="page">
      <${Header} meta=${model.meta} />
    </div>
  `
}
