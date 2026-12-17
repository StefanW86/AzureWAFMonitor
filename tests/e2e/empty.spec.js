import { expect, openDashboard, test } from './fixtures.js'

test('without facts the page explains what to check', async ({ page }) => {
  await openDashboard(page, 'empty')
  await expect(page.getByRole('heading', { name: 'Keine WAF-Logs im Zeitraum' })).toBeVisible()
  await expect(page.getByText('AzureDiagnostics')).toBeVisible()
  await expect(page.getByText('AGWFirewallLogs')).toBeVisible()
  await expect(page.getByRole('listitem')).toHaveCount(3)
  await expect(page.getByRole('group', { name: 'Events' })).toHaveCount(0)
})
