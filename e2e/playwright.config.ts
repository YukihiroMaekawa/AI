import { defineConfig } from '@playwright/test'

export default defineConfig({
  testDir: '.',
  testMatch: '*.spec.ts',
  timeout: 60_000,
  fullyParallel: false,
  workers: 1,
  reporter: 'list',
  globalSetup: './global-setup.ts',
  use: {
    baseURL: 'http://localhost:3101',
    trace: 'retain-on-failure',
  },
  webServer: {
    command: 'bin/rails server -p 3101 -e test',
    cwd: process.cwd(),
    url: 'http://localhost:3101/products',
    reuseExistingServer: false,
    timeout: 120_000,
  },
})
