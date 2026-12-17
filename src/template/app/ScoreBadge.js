import { html } from '#app/html.js'

export function ScoreBadge({ candidate }) {
  return html`
    <span class=${`score score-${candidate.level}`}>
      ${candidate.score.toFixed(2).replace('.', ',')} ${candidate.level}
    </span>
  `
}
