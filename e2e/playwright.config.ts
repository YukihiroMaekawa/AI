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
    // バッチ進捗のリアルタイム配信（Action Cable）をプロセス間で届けるため、
    // E2E では test 環境でも Redis アダプタを使う（要: ローカル Redis 起動）
    env: {
      CABLE_ADAPTER: 'redis',
      REDIS_URL: 'redis://localhost:6379/0',
    },
  },
})
