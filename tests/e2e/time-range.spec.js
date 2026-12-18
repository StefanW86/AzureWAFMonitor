import { expect, openDashboard, test } from './fixtures.js'

const von = (page) => page.getByLabel('Von', { exact: true })
const bis = (page) => page.getByLabel('Bis', { exact: true })
const chip = (page) => page.getByRole('button', { name: /^Filter Zeit .* entfernen$/ })
const hhmm = (ms) => new Date(ms).toISOString().slice(11, 16)
const input = (ms) => new Date(ms).toISOString().slice(0, 16)

// A range of 3:16 h ending an hour before the data end, starting at minute 7 (off the bucket grid).
async function sampleRange(page) {
  await openDashboard(page, 'sample')
  const end = Date.parse(`${await von(page).getAttribute('max')}Z`)
  const from = Math.floor(end / 3600000) * 3600000 - 5 * 3600000 + 7 * 60000
  return { from, to: from + (3 * 60 + 16) * 60000 }
}

test('typing Von and Bis sets the time chip, filters the events and explains the rounding', async ({
  page,
}) => {
  const { from, to } = await sampleRange(page)
  await von(page).fill(input(from))
  await bis(page).fill(input(to))

  await expect(chip(page)).toHaveAccessibleName(
    new RegExp(`${hhmm(from)}–.*${hhmm(to)} entfernen$`),
  )
  expect(page.url()).toContain(`t=${from / 60000}-${to / 60000}`)
  await expect(
    page.getByText(/gerundet auf .* \(Raster \d+ (min|h)\)\. Events minutengenau\./),
  ).toBeVisible()
  const times = await page
    .getByRole('region', { name: 'Events durchsuchen' })
    .locator('tbody tr td:first-child')
    .allInnerTexts()
  expect(times.length).toBeGreaterThan(0)
  for (const text of times) {
    const [, day, month, year, time] = text.match(/^(\d\d)\.(\d\d)\.(\d{4}) (\S+)$/)
    const ms = Date.parse(`${year}-${month}-${day}T${time}Z`)
    expect(ms >= from && ms < to).toBe(true)
  }
})

test('Bis before Von shows an error and keeps the previous range', async ({ page }) => {
  const { from, to } = await sampleRange(page)
  await openDashboard(page, 'sample', `#t=${from / 60000}-${to / 60000}`)
  await expect(von(page)).toHaveValue(input(from))

  await bis(page).fill(input(from - 60 * 60000))
  await expect(page.getByRole('alert')).toHaveText('Bis muss nach Von liegen.')
  await expect(bis(page)).toHaveAttribute('aria-invalid', 'true')
  await expect(chip(page)).toHaveAccessibleName(
    new RegExp(`${hhmm(from)}–.*${hhmm(to)} entfernen$`),
  )
})

test('dragging on the chart fills Von and Bis; removing the chip empties them', async ({
  page,
}) => {
  await openDashboard(page, 'sample')
  const canvas = page.locator('[_echarts_instance_] canvas').first()
  const box = await canvas.boundingBox()
  const y = box.y + box.height * 0.4
  await page.mouse.move(box.x + box.width * 0.3, y)
  await page.mouse.down()
  await page.mouse.move(box.x + box.width * 0.5, y, { steps: 10 })
  await page.mouse.up()

  await expect(chip(page)).toBeVisible()
  await expect(von(page)).not.toHaveValue('')
  await expect(bis(page)).not.toHaveValue('')
  await chip(page).click()
  await expect(von(page)).toHaveValue('')
  await expect(bis(page)).toHaveValue('')
})

test('only Von filters up to the end of the data', async ({ page }) => {
  const { from } = await sampleRange(page)
  await von(page).fill(input(from))
  await expect(chip(page)).toBeVisible()
  expect(page.url()).toMatch(new RegExp(`t=${from / 60000}-\\d+$`))
  await expect(bis(page)).not.toHaveValue('')
})
