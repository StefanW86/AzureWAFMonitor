import { render } from 'preact'
import { App } from '#app/App.js'
import { html } from '#app/html.js'

render(html`<${App} />`, document.getElementById('app'))
