import { defineConfig, devices } from '@playwright/test'

const chromium = (width, height) => ({ ...devices['Desktop Chrome'], viewport: { width, height } })

export default defineConfig({
  testDir: 'tests/e2e',
  globalSetup: './tests/e2e/global-setup.js',
  forbidOnly: !!process.env.CI,
  projects: [
    { name: 'desktop', use: chromium(1440, 900) },
    { name: 'narrow', use: chromium(1280, 800) },
    { name: 'wide', use: chromium(1920, 1080) },
  ],
  use: { colorScheme: 'dark' },
})
