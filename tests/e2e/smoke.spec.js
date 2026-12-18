import { expect, openDashboard, test } from './fixtures.js'

const allowedRequest =
  /^(file:|data:|https:\/\/cdn\.jsdelivr\.net\/|https:\/\/fonts\.(googleapis|gstatic)\.com\/)/

test('sample dashboard shows the header with the time range', async ({ page }) => {
  const errors = []
  const requests = []
  page.on('console', (message) => message.type() === 'error' && errors.push(message.text()))
  page.on('pageerror', (error) => errors.push(error.message))
  page.on('request', (request) => requests.push(request.url()))

  await openDashboard(page, 'sample')

  const header = page.getByRole('banner')
  await expect(header.getByRole('heading', { level: 1, name: 'WAF Monitor' })).toBeVisible()
  await expect(header).toContainText(
    /\d{2}\.\d{2}\.\d{4} \d{2}:\d{2} – \d{2}\.\d{2}\.\d{4} \d{2}:\d{2}/,
  )
  expect(errors).toEqual([])
  expect(requests.filter((url) => !allowedRequest.test(url))).toEqual([])
})
