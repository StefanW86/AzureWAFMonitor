import { expect, openDashboard, test } from './fixtures.js'

const search = (page) => page.getByRole('region', { name: 'Events durchsuchen' })
const dialog = (page) => page.getByRole('dialog')

async function openBlockedRequest(page) {
  await openDashboard(page, 'sample')
  await page.getByRole('searchbox', { name: 'Suchbegriff' }).fill('checkout')
  await page.keyboard.press('Enter')
  await expect(search(page).getByText(/^[\d.]+ Events/)).toBeVisible()
  const row = search(page).getByRole('row').filter({ hasText: 'Blocked' }).first()
  const cell = row.getByRole('cell').last()
  await cell.scrollIntoViewIfNeeded()
  const box = await cell.boundingBox()
  // Right of the message text, still inside the row.
  await page.mouse.click(box.x + box.width - 4, box.y + box.height / 2)
  await expect(dialog(page)).toBeVisible()
}

test('search by Enter shows the hit count and a click on a blocked row opens the request', async ({
  page,
}) => {
  await openBlockedRequest(page)
  await expect(dialog(page)).toContainText(/Anomaly Score \d+ · blockiert/)
  expect(await dialog(page).getByRole('row').count()).toBeGreaterThanOrEqual(3)
  await page.keyboard.press('Escape')
  await expect(dialog(page)).toBeHidden()
  expect(page.url()).not.toContain('tx=')
})

test('the client ip in the request detail sets the ip filter and closes the dialog', async ({
  page,
}) => {
  await openBlockedRequest(page)
  const ip = await dialog(page)
    .getByRole('button', { name: /^\d+\.\d+\.\d+\.\d+$/ })
    .innerText()
  await dialog(page).getByRole('button', { name: ip }).click()
  await expect(dialog(page)).toBeHidden()
  await expect(page.getByRole('button', { name: `Filter Client-IP ${ip} entfernen` })).toBeVisible()
  await expect(page.getByRole('group', { name: 'Events' })).not.toContainText('1.996')
})

test('the candidate link in the request detail sets cand', async ({ page }) => {
  await openBlockedRequest(page)
  await dialog(page)
    .getByRole('button', { name: /öffnen/ })
    .first()
    .click()
  expect(page.url()).toContain('cand=')
})

test('a click on an ip in the table filters without opening the request', async ({ page }) => {
  await openDashboard(page, 'sample')
  const ip = search(page)
    .getByRole('button', { name: /^\d+\.\d+\.\d+\.\d+$/ })
    .first()
  const text = await ip.innerText()
  await ip.click()
  await expect(
    page.getByRole('button', { name: `Filter Client-IP ${text} entfernen` }),
  ).toBeVisible()
  await expect(dialog(page)).toBeHidden()
})

test('the score of a candidate link uses the German decimal comma', async ({ page }) => {
  await openBlockedRequest(page)
  await expect(
    dialog(page)
      .getByRole('button', { name: /öffnen/ })
      .first(),
  ).toHaveText(/^\d,\d\d · öffnen$/)
})

test('a click on host, uri, action or message in the table sets its filter without a dialog', async ({
  page,
}) => {
  await openDashboard(page, 'sample')
  const row = search(page).getByRole('row').filter({ hasText: 'Blocked' }).first()
  const host = await row.getByRole('button', { name: /\.example$/ }).innerText()
  await row.getByRole('button', { name: host }).click()
  await expect(page.getByRole('button', { name: `Filter Host ${host} entfernen` })).toBeVisible()
  await expect(dialog(page)).toBeHidden()

  const first = search(page).getByRole('row').filter({ hasText: 'Blocked' }).first()
  await first.getByRole('button', { name: 'Filter Aktion Blocked' }).click()
  await expect(page.getByRole('button', { name: 'Filter Aktion Blocked entfernen' })).toBeVisible()

  const uri = first.getByRole('button', { name: /^\// })
  const path = (await uri.innerText()).split('?')[0]
  await uri.click()
  await expect(page.getByRole('button', { name: `Filter URI ${path} entfernen` })).toBeVisible()

  const rule = await first.getByRole('cell').nth(2).innerText()
  await first.getByRole('button', { name: /Anomaly Score Exceeded/ }).click()
  await expect(page.getByRole('button', { name: `Filter Regel ${rule} entfernen` })).toBeVisible()
  await expect(dialog(page)).toBeHidden()
})

test('host and uri in the request detail set their filter and close the dialog', async ({
  page,
}) => {
  await openBlockedRequest(page)
  const host = await dialog(page)
    .getByRole('button', { name: /\.example$/ })
    .innerText()
  await dialog(page).getByRole('button', { name: host }).click()
  await expect(dialog(page)).toBeHidden()
  await expect(page.getByRole('button', { name: `Filter Host ${host} entfernen` })).toBeVisible()

  await openBlockedRequest(page)
  const uri = dialog(page).getByRole('button', { name: /^\// })
  const path = (await uri.innerText()).split('?')[0]
  await uri.click()
  await expect(dialog(page)).toBeHidden()
  await expect(page.getByRole('button', { name: `Filter URI ${path} entfernen` })).toBeVisible()
})

test('the event list pages by 20, keeps the chosen size and returns to page 1 on a filter', async ({
  page,
}) => {
  await openDashboard(page, 'sample')
  const rows = search(page).locator('tbody tr')
  const pager = search(page).getByRole('navigation', { name: 'Seiten Events' })
  await expect(rows).toHaveCount(20)
  await expect(pager).toContainText(/Zeige 1–20 von [\d.]+/)
  await expect(pager.getByRole('button', { name: 'Vorherige Seite' })).toBeDisabled()
  await pager.getByRole('button', { name: 'Nächste Seite' }).click()
  await expect(pager).toContainText('Zeige 21–40 von')
  await expect(pager).toContainText('Seite 2 von')

  await pager.getByLabel('Zeilen pro Seite').selectOption('50')
  await expect(rows).toHaveCount(50)
  await expect(pager).toContainText('Zeige 1–50 von')
  await page.reload()
  await expect(pager.getByLabel('Zeilen pro Seite')).toHaveValue('50')
  await expect(rows).toHaveCount(50)

  await pager.getByRole('button', { name: 'Letzte Seite' }).click()
  await expect(pager.getByRole('button', { name: 'Nächste Seite' })).toBeDisabled()
  await rows
    .first()
    .getByRole('button', { name: /^\d+\.\d+\.\d+\.\d+$/ })
    .click()
  await expect(pager).toContainText('Zeige 1–')
})

test('a blocked request explains why and marks its triggers', async ({ page }) => {
  await openBlockedRequest(page)
  const box = dialog(page).getByRole('region', { name: 'Warum blockiert?' })
  await expect(box).toContainText(
    /Regel \d+ \(Auswertung\) hat geblockt: Anomaly Score \d+ ≥ Schwelle/,
  )
  await expect(box).toContainText('Ausgelöst durch:')
  const triggerRows = dialog(page).getByRole('row').filter({ hasText: 'Auslöser' })
  expect(await triggerRows.count()).toBeGreaterThan(0)
  const firstRule = await triggerRows.first().getByRole('cell').nth(1).innerText()
  await expect(box).toContainText(firstRule)
})

test('a blocked event names its triggers; a trigger sets the rule filter', async ({ page }) => {
  await openDashboard(page, 'sample')
  const row = search(page)
    .getByRole('row')
    .filter({ hasText: /Auslöser: \d+/ })
    .first()
  await expect(row).toContainText('Blocked')
  const trigger = row.getByRole('button', { name: /^Filter Regel \d+$/ }).first()
  const rule = (await trigger.getAttribute('aria-label')).replace('Filter Regel ', '')
  await trigger.click()
  await expect(page.getByRole('button', { name: `Filter Regel ${rule} entfernen` })).toBeVisible()
  await expect(dialog(page)).toBeHidden()
})
