import { useEffect, useRef } from 'preact/hooks'
import { formatMinute } from '#app/format.js'
import { html } from '#app/html.js'
import { fillSeries, selectionRange } from '#app/timeSeries.js'

const actionColors = { Blocked: '#e5484d', Matched: '#d9951c', Detected: '#3b82f6' }
const otherColor = '#8a94ad'
const actionOrder = Object.keys(actionColors)
const axisLine = '#26314f'
const textStyle = { color: '#9aa3b8', fontSize: 11 }

const label = (minute, tz) => formatMinute(new Date(minute * 60000).toISOString(), tz)

function buildOption(series, tz) {
  const present = new Set(series.flatMap((bucket) => Object.keys(bucket.byAction)))
  const actions = [
    ...actionOrder.filter((action) => present.has(action)),
    ...[...present].filter((action) => !actionOrder.includes(action)).sort(),
  ]
  return {
    animation: false,
    aria: { enabled: true },
    grid: { left: 40, right: 8, top: 28, bottom: 24 },
    legend: { top: 0, left: 0, textStyle, itemWidth: 10, itemHeight: 10 },
    tooltip: {
      trigger: 'axis',
      axisPointer: { type: 'shadow' },
      backgroundColor: '#111833',
      borderColor: '#1e2a4a',
      textStyle: { color: '#e6e9f2', fontSize: 12 },
    },
    toolbox: { show: false },
    brush: {
      xAxisIndex: 0,
      brushType: 'lineX',
      brushMode: 'single',
      outOfBrush: { colorAlpha: 0.35 },
      brushStyle: { color: 'rgba(147,180,255,0.08)', borderColor: '#93b4ff' },
    },
    xAxis: {
      type: 'category',
      data: series.map((bucket) => label(bucket.t, tz)),
      axisLine: { lineStyle: { color: axisLine } },
      axisTick: { show: false },
      axisLabel: { ...textStyle, hideOverlap: true },
    },
    yAxis: {
      type: 'value',
      splitLine: { lineStyle: { color: axisLine } },
      axisLabel: textStyle,
    },
    series: actions.map((action) => ({
      name: action,
      type: 'bar',
      stack: 'actions',
      barCategoryGap: '15%',
      itemStyle: { color: actionColors[action] ?? otherColor },
      emphasis: { disabled: true },
      data: series.map((bucket) => bucket.byAction[action] ?? 0),
    })),
  }
}

// Draws the selection of the time filter; null clears it.
function showSelection(chart, series, step, time) {
  const range = selectionRange(series, step, time)
  const areas = range
    ? [{ brushType: 'lineX', xAxisIndex: 0, coordRange: [range.from - 0.5, range.to + 0.5] }]
    : []
  chart.dispatchAction({ type: 'brush', areas })
}

export function Timeline({ model, state, actions, agg }) {
  const box = useRef(null)
  const chart = useRef(null)
  const latest = useRef({})
  const { from, to, stepMinutes } = model.meta
  const series = fillSeries(agg.series, from, to, stepMinutes)
  latest.current = { series, step: stepMinutes, time: state.time, actions }

  useEffect(() => {
    const instance = echarts.init(box.current)
    chart.current = instance
    instance.on('brushEnd', ({ areas }) => {
      const { series, step, time, actions } = latest.current
      if (areas.length === 0) {
        // A click inside the selection clears the drawn area only; the filter stays.
        showSelection(instance, series, step, time)
        return
      }
      const [start, end] = areas[0].coordRange
      const first = Math.max(0, Math.round(start))
      const last = Math.min(series.length - 1, Math.round(end))
      actions.setTimeRange({ from: series[first].t, to: series[last].t + step })
    })
    const observer = new ResizeObserver(() => instance.resize())
    observer.observe(box.current)
    return () => {
      observer.disconnect()
      instance.dispose()
    }
  }, [])

  useEffect(() => {
    chart.current.setOption(buildOption(series, state.tz), true)
    // The brush component exists only after setOption.
    chart.current.dispatchAction({
      type: 'takeGlobalCursor',
      key: 'brush',
      brushOption: { brushType: 'lineX', brushMode: 'single' },
    })
    showSelection(chart.current, series, stepMinutes, state.time)
  }, [agg.series, state.tz, state.time, from, to, stepMinutes])

  return html`
    <section class="panel" aria-label="Aktivität über die Zeit">
      <h2>Aktivität über die Zeit</h2>
      <p class="timeline-hint">Bereich ziehen, um den Zeitraum zu filtern</p>
      <div class="timeline-chart" ref=${box}></div>
    </section>
  `
}
