import { expect, openDashboard, test } from './fixtures.js'

const dialog = (page) => page.getByRole('dialog')

async function openAuthorizationRequest(page, name) {
  await openDashboard(page, name)
  await page.getByRole('searchbox', { name: 'Suchbegriff' }).fill('authorization')
  await page.keyboard.press('Enter')
  const row = page.getByRole('region', { name: 'Events durchsuchen' }).getByRole('row').nth(1)
  const cell = row.getByRole('cell').last()
  await cell.scrollIntoViewIfNeeded()
  const box = await cell.boundingBox()
  await page.mouse.click(box.x + box.width - 4, box.y + box.height / 2)
  await expect(dialog(page)).toBeVisible()
}

test('the sample dashboard truncates values and masks credentials', async ({ page }) => {
  await openAuthorizationRequest(page, 'sample')
  await expect(dialog(page)).toContainText('Authorization = ***')
  await page.keyboard.press('Escape')
  await page.getByRole('searchbox', { name: 'Suchbegriff' }).fill('')
  await page
    .getByRole('region', { name: 'FP-Kandidaten' })
    .getByRole('row')
    .nth(2)
    .getByRole('cell')
    .nth(4)
    .click()
  await expect(dialog(page)).toContainText('Gekürzt auf 40 Zeichen')
})

test('the full-values dashboard shows values untruncated and unmasked', async ({ page }) => {
  await openAuthorizationRequest(page, 'full-values')
  await expect(dialog(page)).toContainText('Authorization = Bearer eyJhbGciOiJIUzI1NiJ9.')
  await expect(dialog(page)).not.toContainText('***')
  await page.keyboard.press('Escape')
  await page
    .getByRole('region', { name: 'FP-Kandidaten' })
    .getByRole('row')
    .nth(1)
    .getByRole('cell')
    .nth(4)
    .click()
  await expect(dialog(page)).not.toContainText('Gekürzt auf 40 Zeichen')
  await expect(dialog(page)).not.toContainText('…')
})
