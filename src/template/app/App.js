import { EmptyState } from '#app/EmptyState.js'
import { EventSearch } from '#app/EventSearch.js'
import { FilterBar } from '#app/FilterBar.js'
import { FpCandidates } from '#app/FpCandidates.js'
import { aggregate } from '#app/filter.js'
import { Header } from '#app/Header.js'
import { useHashState } from '#app/hashState.js'
import { html } from '#app/html.js'
import { Kpis } from '#app/Kpis.js'
import { model } from '#app/model.js'
import { RequestDetail } from '#app/RequestDetail.js'
import { Timeline } from '#app/Timeline.js'
import { TopLists } from '#app/TopLists.js'
import { TruncatedBanner } from '#app/TruncatedBanner.js'

export function App() {
  const [state, actions] = useHashState(model.dims)
  if (model.facts.t.length === 0) {
    return html`
      <div class="page">
        <${Header} meta=${model.meta} state=${state} actions=${actions} />
        <${EmptyState} meta=${model.meta} tz=${state.tz} />
      </div>
    `
  }
  const agg = aggregate(model, state)
  const props = { model, state, actions, agg }
  return html`
    <div class="page">
      <${Header} meta=${model.meta} state=${state} actions=${actions} />
      <${FilterBar} ...${props} />
      <${TruncatedBanner} meta=${model.meta} />
      <${Kpis} ...${props} />
      <${Timeline} ...${props} />
      <${TopLists} ...${props} />
      <${FpCandidates} ...${props} />
      <${EventSearch} ...${props} />
      <${RequestDetail} ...${props} />
    </div>
  `
}
