import { expect, openDashboard, test } from './fixtures.js'

// Sample data sorted by score: 942430 (hoch, StartsWith), 942100 (hoch), 931130 (hoch, alternatives), 942110 (niedrig).
const table = (page) => page.getByRole('region', { name: 'FP-Kandidaten' })
const dataRows = (page) =>
  table(page)
    .getByRole('row')
    .filter({ has: page.getByRole('checkbox') })
const dialog = (page) => page.getByRole('dialog')
// Chromium on Windows returns the clipboard text with CRLF.
const clipboard = async (page) =>
  (await page.evaluate(() => navigator.clipboard.readText())).replaceAll('\r\n', '\n')

test.beforeEach(async ({ context }) => {
  await context.grantPermissions(['clipboard-read', 'clipboard-write'])
})

test('the table lists the candidates by score and a row click opens the dialog with the snippet', async ({
  page,
}) => {
  await openDashboard(page, 'sample')
  await expect(dataRows(page)).toHaveCount(4)
  await expect(dataRows(page).first()).toContainText('hoch')
  await expect(dataRows(page).last()).toContainText('Wahrscheinlich Angriff')
  await expect(dataRows(page).first()).toContainText('StartsWith')

  await dataRows(page).first().getByRole('cell').nth(4).click()
  await expect(dialog(page)).toContainText('Warum dieser Score?')
  await expect(dialog(page)).toContainText('wahrscheinlich False Positive')
  await expect(dialog(page)).toContainText('Gekürzt auf 40 Zeichen')
  const snippet = dialog(page).locator('pre')
  await expect(snippet).toContainText('RequestCookieValues')
  await expect(snippet).toContainText('excluded_rules  = ["942430"]')

  await dialog(page).getByRole('button', { name: 'Snippet kopieren' }).click()
  await expect(dialog(page).getByRole('button', { name: 'Kopiert' })).toBeVisible()
  expect(await clipboard(page)).toBe(await snippet.textContent())
})

test('a candidate that cannot be excluded offers alternatives', async ({ page }) => {
  await openDashboard(page, 'sample')
  await dataRows(page).filter({ hasText: '931130' }).getByRole('cell').nth(4).click()
  await expect(dialog(page)).toContainText('Nicht per Exclusion lösbar.')
  const radios = dialog(page).getByRole('radio')
  await expect(radios.first()).toBeChecked()
  await expect(dialog(page).locator('pre')).toContainText('azurerm_web_application_firewall_policy')

  await radios.nth(1).check()
  await expect(dialog(page).locator('pre')).toContainText('rule_group_override')
  await expect(dialog(page).locator('pre')).not.toContainText(
    'azurerm_web_application_firewall_policy',
  )
})

test('an unknown candidate in the hash opens no dialog', async ({ page }) => {
  await openDashboard(page, 'sample', '#cand=nope')
  await expect(dataRows(page)).toHaveCount(4)
  await expect(dialog(page)).toHaveCount(0)
})

test('selected candidates persist and merge into one block per policy', async ({ page }) => {
  await openDashboard(page, 'sample')
  await page.getByRole('checkbox', { name: '942430 sess_* auswählen' }).check()
  await page.getByRole('checkbox', { name: '942100 sessionId auswählen' }).check()
  await expect(dialog(page)).toHaveCount(0)
  const open = page.getByRole('button', { name: /ausgewählt · Terraform-Block anzeigen/ })
  await expect(open).toHaveText('2 ausgewählt · Terraform-Block anzeigen')

  await page.reload()
  await expect(open).toHaveText('2 ausgewählt · Terraform-Block anzeigen')
  await open.click()
  await expect(dialog(page).getByRole('tab', { name: 'waf-pol-shop (2)' })).toBeVisible()
  await expect(dialog(page).getByRole('tab')).toHaveCount(1)
  const block = dialog(page).locator('pre')
  const generatedAt = await page.evaluate(
    () => JSON.parse(document.getElementById('waf-data').textContent).meta.generatedAt,
  )
  const [year, month, day] = generatedAt.slice(0, 10).split('-')
  await expect(block).toContainText(
    `# waf-pol-shop · 2 Exclusions · erzeugt ${day}.${month}.${year}`,
  )
  expect((await block.textContent()).match(/exclusion \{/g)).toHaveLength(2)

  await dialog(page).getByRole('button', { name: 'Block kopieren' }).click()
  await expect(dialog(page).getByRole('button', { name: 'Kopiert' })).toBeVisible()
  expect(await clipboard(page)).toBe(await block.textContent())

  await dialog(page).getByRole('button', { name: 'Auswahl leeren' }).click()
  await expect(open).toBeDisabled()
  await expect(open).toHaveText('0 ausgewählt · Terraform-Block anzeigen')
})

test('a filter narrows the table and notes that the figures cover the whole period', async ({
  page,
}) => {
  await openDashboard(page, 'sample')
  await page
    .getByRole('region', { name: 'Top-Regeln' })
    .getByRole('button', { name: /931130/ })
    .click()
  await expect(dataRows(page)).toHaveCount(1)
  await expect(dataRows(page)).toContainText('931130')
  await expect(page.getByText('Kennzahlen beziehen sich auf den gesamten Zeitraum.')).toBeVisible()

  await openDashboard(page, 'sample', '#f=rule:931130,gateway:agw-prod-weu')
  await expect(page.getByText('Keine FP-Kandidaten für diese Filter')).toBeVisible()
})

test('the dialog link filters the dashboard by rule and policy and closes', async ({ page }) => {
  await openDashboard(page, 'sample')
  await dataRows(page).first().getByRole('cell').nth(4).click()
  await dialog(page)
    .getByRole('button', { name: /Alle 160 Events im Dashboard filtern/ })
    .click()
  await expect(dialog(page)).toHaveCount(0)
  await expect(page.getByRole('button', { name: 'Filter Regel 942430 entfernen' })).toBeVisible()
  await expect(
    page.getByRole('button', { name: 'Filter Policy waf-pol-shop entfernen' }),
  ).toBeVisible()
})

test('Enter on a selection checkbox does not open the dialog', async ({ page }) => {
  await openDashboard(page, 'sample')
  const box = page.getByRole('checkbox', { name: '942100 sessionId auswählen' })
  await box.focus()
  await page.keyboard.press('Enter')
  await expect(dialog(page)).toHaveCount(0)
})

test('without a clipboard API the copy button says so', async ({ page }) => {
  await page.addInitScript(() =>
    Object.defineProperty(navigator, 'clipboard', { value: undefined }),
  )
  await openDashboard(page, 'sample')
  await dataRows(page).first().getByRole('cell').nth(4).click()
  await dialog(page).getByRole('button', { name: 'Snippet kopieren' }).click()
  await expect(
    dialog(page).getByRole('button', { name: 'Kopieren nicht möglich – Text markieren' }),
  ).toBeVisible()
})

test('dialogs have the widths of the design', async ({ page }) => {
  await openDashboard(page, 'sample')
  await dataRows(page).first().getByRole('cell').nth(4).click()
  expect((await dialog(page).boundingBox()).width).toBe(920)
  await page.keyboard.press('Escape')

  await page.getByRole('checkbox', { name: '942430 sess_* auswählen' }).check()
  await page.getByRole('button', { name: /ausgewählt · Terraform-Block anzeigen/ }).click()
  expect((await dialog(page).boundingBox()).width).toBe(1080)
})

test('Esc in the block dialog returns the focus to its button, or to the table head when it is disabled', async ({
  page,
}) => {
  await openDashboard(page, 'sample')
  await page.getByRole('checkbox', { name: '942430 sess_* auswählen' }).check()
  const open = page.getByRole('button', { name: /ausgewählt · Terraform-Block anzeigen/ })
  await open.click()
  await expect(dialog(page)).toBeVisible()
  await page.keyboard.press('Escape')
  await expect(open).toBeFocused()

  await open.click()
  await expect(dialog(page)).toBeVisible()
  await dialog(page).getByRole('button', { name: 'Auswahl leeren' }).click()
  await page.keyboard.press('Escape')
  await expect(open).toBeDisabled()
  await expect(table(page).getByRole('table')).toBeFocused()
})

test('the copy result is announced politely and the hint has its spacing', async ({ page }) => {
  await openDashboard(page, 'sample')
  await page.getByRole('checkbox', { name: '942430 sess_* auswählen' }).check()
  await page.getByRole('button', { name: /ausgewählt · Terraform-Block anzeigen/ }).click()
  await expect(dialog(page)).toContainText(
    'der Ressource azurerm_web_application_firewall_policy für',
  )
  await dialog(page).getByRole('button', { name: 'Block kopieren' }).click()
  await expect(dialog(page).locator('[aria-live="polite"]')).toHaveText('Kopiert')
})

test('the candidate search narrows the table and pages through the hits', async ({ page }) => {
  await openDashboard(page, 'sample')
  const pager = table(page).getByRole('navigation', { name: 'Seiten FP-Kandidaten' })
  await expect(pager).toContainText('Zeige 1–4 von 4')
  await expect(pager.getByRole('button', { name: 'Nächste Seite' })).toBeDisabled()

  await table(page).getByRole('searchbox', { name: 'Kandidaten durchsuchen' }).fill('SESSIONID')
  await page.keyboard.press('Enter')
  await expect(dataRows(page)).toHaveCount(1)
  await expect(dataRows(page)).toContainText('sessionId')

  await table(page).getByRole('searchbox', { name: 'Kandidaten durchsuchen' }).fill('gibt es nicht')
  await table(page).getByRole('button', { name: 'Suchen' }).click()
  await expect(table(page).getByText('Keine FP-Kandidaten für diese Filter')).toBeVisible()
  await expect(pager).toBeHidden()
})

test('the dialog of a candidate with blocked requests names their number', async ({ page }) => {
  await openDashboard(page, 'sample')
  await dataRows(page).filter({ hasText: 'sessionId' }).getByRole('cell').nth(3).click()
  await expect(dialog(page).getByText(/^Beteiligt an [\d.]+ blockierten Requests$/)).toBeVisible()
  await expect(dialog(page)).not.toContainText('davon')
})
