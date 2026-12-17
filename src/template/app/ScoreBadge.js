import { formatScore } from '#app/format.js'
import { html } from '#app/html.js'

export function ScoreBadge({ candidate }) {
  return html`
    <span class=${`score score-${candidate.level}`}>
      ${formatScore(candidate.score)} ${candidate.level}
    </span>
  `
}
