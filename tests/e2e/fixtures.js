import { readFile } from 'node:fs/promises'
import path from 'node:path'
import { pathToFileURL } from 'node:url'
import { test as base } from '@playwright/test'

const root = path.resolve(import.meta.dirname, '../..')

// Serves https://cdn.jsdelivr.net/npm/<package>@<version>/<file> from node_modules/<package>/<file>.
async function serveFromNodeModules(route) {
  const { pathname } = new URL(route.request().url())
  const [, pkg, file] = pathname.match(/^\/npm\/((?:@[^/]+\/)?[^@/]+)@[^/]+\/(.+)$/)
  await route.fulfill({
    body: await readFile(path.join(root, 'node_modules', pkg, file)),
    contentType: 'text/javascript',
    headers: { 'Access-Control-Allow-Origin': '*' },
  })
}

export const test = base.extend({
  page: async ({ page }, use) => {
    await page.route('https://cdn.jsdelivr.net/**', serveFromNodeModules)
    // Keeps the tests offline; the fallback fonts are fine for assertions.
    await page.route('https://fonts.googleapis.com/**', (route) =>
      route.fulfill({ body: '', contentType: 'text/css' }),
    )
    await use(page)
  },
})

export async function openDashboard(page, name, hash = '') {
  await page.goto(pathToFileURL(path.join(root, '.e2e', `${name}.html`)).href + hash)
}

export { expect } from '@playwright/test'
