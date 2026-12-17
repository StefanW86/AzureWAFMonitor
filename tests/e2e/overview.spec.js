import { expect, openDashboard, test } from './fixtures.js'

// Totals of the fixed sample data (seeded generator).
const events = (page) => page.getByRole('group', { name: 'Events' })

test('tiles show the sample totals and the truncation notice', async ({ page }) => {
  await openDashboard(page, 'sample')
  await expect(events(page)).toContainText('1.996')
  await expect(page.getByRole('group', { name: 'Blocked' })).toContainText('710')
  await expect(page.getByRole('group', { name: 'Matched' })).toContainText('1.146')
  await expect(page.getByRole('group', { name: 'Detected' })).toContainText('140')
  await expect(page.getByRole('group', { name: 'Client-IPs' })).toContainText('213')
  await expect(page.getByRole('group', { name: 'Regeln' })).toContainText('48')
  await expect(page.getByRole('status')).toContainText(
    'Eventliste gekürzt: 1.000 von 1.996 Events eingebettet.',
  )
})

test('a click on a top list row filters, survives a reload and can be removed', async ({
  page,
}) => {
  await openDashboard(page, 'sample')
  const row = page
    .getByRole('region', { name: 'Top-Regeln' })
    .getByRole('button', { name: /942100/ })
  const box = await row.boundingBox()
  // Right of the text, on the bar.
  await page.mouse.click(box.x + box.width * 0.6, box.y + box.height / 2)

  await expect(page.getByRole('button', { name: 'Filter Regel 942100 entfernen' })).toBeVisible()
  await expect(events(page)).toContainText('400')
  expect(page.url()).toContain('rule:942100')

  await page.reload()
  await expect(events(page)).toContainText('400')

  await page.getByRole('button', { name: 'Filter Regel 942100 entfernen' }).click()
  await expect(events(page)).toContainText('1.996')
})

test('the gateway select sets a chip and reset removes all chips', async ({ page }) => {
  await openDashboard(page, 'sample')
  await page.getByLabel('Gateway').selectOption('agw-prod-neu')
  await expect(events(page)).toContainText('400')
  await page.getByLabel('Policy').selectOption('waf-pol-api')
  await expect(page.getByRole('button', { name: /^Filter .* entfernen$/ })).toHaveCount(2)

  await page.getByRole('button', { name: 'Alle zurücksetzen' }).click()
  await expect(page.getByRole('button', { name: /^Filter .* entfernen$/ })).toHaveCount(0)
  await expect(events(page)).toContainText('1.996')
})

test.describe('local time', () => {
  test.use({ timezoneId: 'Europe/Berlin' })

  test('switching to local time shifts the range by one hour', async ({ page }) => {
    await openDashboard(page, 'sample')
    const meta = page.locator('.header-meta')
    const clock = async () => (await meta.textContent()).match(/(\d{2}):(\d{2}) –/).slice(1, 3)
    const [utcHour, utcMinute] = await clock()

    await page.getByRole('button', { name: 'Lokalzeit' }).click()
    await expect(page.getByRole('button', { name: 'Lokalzeit' })).toHaveAttribute(
      'aria-pressed',
      'true',
    )
    const [localHour, localMinute] = await clock()
    expect((Number(utcHour) + 1) % 24).toBe(Number(localHour))
    expect(localMinute).toBe(utcMinute)
    expect(page.url()).toContain('tz=local')
  })
})

test('filters without hits show a message and can be reset', async ({ page }) => {
  await openDashboard(page, 'sample', '#f=rule:942100,ip:192.0.2.66')
  await expect(page.getByText('Keine Events für diese Filter').first()).toBeVisible()
  await page.getByRole('button', { name: 'Filter zurücksetzen' }).first().click()
  await expect(events(page)).toContainText('1.996')
})

test('the overview fits the page without horizontal scrolling', async ({ page }) => {
  await openDashboard(page, 'sample', '#f=gateway:agw-prod-weu')
  const overflow = await page.evaluate(
    () => document.documentElement.scrollWidth - document.documentElement.clientWidth,
  )
  expect(overflow).toBe(0)
  const tops = page.getByRole('region', { name: /^Top-/ })
  await expect(tops).toHaveCount(4)
  const boxes = await tops.evaluateAll((nodes) => nodes.map((n) => n.getBoundingClientRect().top))
  expect(new Set(boxes).size).toBe(1)
})

test('two filter actions in one event handler both take effect', async ({ page }) => {
  await openDashboard(page, 'sample')
  await page.evaluate(() => {
    const click = (name) =>
      document.querySelector(`section[aria-label="${name}"] button.top-row`).click()
    click('Top-Regeln')
    click('Top-Hosts')
  })
  await expect.poll(() => page.evaluate(() => location.hash)).toMatch(/rule:.*host:|host:.*rule:/)
})

test('a second value in a top list is added with OR and a click on a filtered value removes it', async ({
  page,
}) => {
  await openDashboard(page, 'sample')
  const rules = page.getByRole('region', { name: 'Top-Regeln' })
  await rules.getByRole('button', { name: /942100/ }).click()
  await expect(rules.getByRole('button', { name: /942100/ })).toHaveAttribute(
    'aria-pressed',
    'true',
  )
  const second = rules.getByRole('button', { pressed: false }).first()
  const secondRule = (await second.locator('.top-label').innerText()).trim()
  await second.click()
  expect(decodeURIComponent(page.url())).toContain(`rule:942100,rule:${secondRule}`)
  await expect(rules.getByRole('button', { pressed: true })).toHaveCount(2)

  await rules.getByRole('button', { name: /942100/ }).click()
  expect(decodeURIComponent(page.url())).toContain(`rule:${secondRule}`)
  expect(page.url()).not.toContain('942100')
})

test('the selects add a value and show the placeholder again', async ({ page }) => {
  await openDashboard(page, 'sample')
  const select = page.locator('label.select-label', { hasText: 'Host' }).locator('select')
  const hosts = await select.locator('option').allInnerTexts()
  await select.selectOption({ index: 1 })
  await expect(
    page.getByRole('button', { name: `Filter Host ${hosts[1]} entfernen` }),
  ).toBeVisible()
  await expect(select).toHaveValue('')
  await select.selectOption({ index: 2 })
  await expect(
    page.getByRole('button', { name: `Filter Host ${hosts[2]} entfernen` }),
  ).toBeVisible()
  await expect(select).toHaveValue('')
})
