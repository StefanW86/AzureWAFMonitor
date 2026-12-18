import { expect, openDashboard, test } from './fixtures.js'

const events = (page) => page.getByRole('group', { name: 'Events' })
const chip = (page) => page.getByRole('button', { name: /^Filter Zeit .* entfernen$/ })
const canvas = (page) => page.locator('[_echarts_instance_] canvas').first()

async function drag(page, from, to) {
  const box = await canvas(page).boundingBox()
  const y = box.y + box.height * 0.4
  await page.mouse.move(box.x + box.width * from, y)
  await page.mouse.down()
  await page.mouse.move(box.x + box.width * ((from + to) / 2), y, { steps: 5 })
  await page.mouse.move(box.x + box.width * to, y, { steps: 5 })
  await page.mouse.up()
}

test('the chart renders with a legend of the present actions', async ({ page }) => {
  await openDashboard(page, 'sample')
  await expect(canvas(page)).toBeVisible()
  await expect(page.getByRole('region', { name: 'Aktivität über die Zeit' })).toContainText(
    'Bereich ziehen, um den Zeitraum zu filtern',
  )
  // ECharts draws the legend on the canvas; its entries are exposed through the aria label.
  await expect(page.locator('[_echarts_instance_]')).toHaveAttribute(
    'aria-label',
    /Blocked.*Matched.*Detected/,
  )
})

test('dragging over the chart sets the time filter', async ({ page }) => {
  await openDashboard(page, 'sample')
  await expect(events(page)).toContainText('1.996')
  await canvas(page).waitFor()
  await drag(page, 0.3, 0.5)

  await expect(chip(page)).toBeVisible()
  expect(page.url()).toMatch(/t=\d+-\d+/)
  await expect(events(page)).not.toContainText('1.996')
  await expect(events(page)).not.toContainText(/^Events\s*0$/)
})

test('a click without dragging changes nothing', async ({ page }) => {
  await openDashboard(page, 'sample')
  const box = await canvas(page).boundingBox()
  await page.mouse.click(box.x + box.width * 0.4, box.y + box.height * 0.4)
  await expect(chip(page)).toHaveCount(0)
  await expect(events(page)).toContainText('1.996')
})

test('a time range in the hash shows the chip and the chip removes it', async ({ page }) => {
  await openDashboard(page, 'sample')
  await canvas(page).waitFor()
  await drag(page, 0.3, 0.5)
  await expect(chip(page)).toBeVisible()
  const hash = new URL(page.url()).hash

  await openDashboard(page, 'sample', hash)
  await expect(chip(page)).toBeVisible()
  await expect(events(page)).not.toContainText('1.996')

  await chip(page).click()
  await expect(chip(page)).toHaveCount(0)
  await expect(events(page)).toContainText('1.996')
})
