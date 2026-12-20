import { defineConfig } from '@playwright/test'

export default defineConfig({
  testDir: '.',
  testMatch: '*.spec.ts',
  timeout: 60_000,
  fullyParallel: false,
  workers: 1,
  // リトライはしない。画面遷移直後の入力が遷移前の一覧画面に当たる問題は
  // helpers の clickLink（遷移完了待ち）と main 内への探索範囲の限定で
  // 根本対策したため、失敗はそのまま検出できる状態にする
  retries: 0,
  reporter: 'list',
  // ワーカー連動specはGoodJobワーカーを起動し、キューに残った他specの
  // バッチ・Webhook配送まで処理して共有DBの状態を変えうる。そのため
  // ファイル名順に頼らず、project依存で「ワーカーなしの全specが終わって
  // から worker-batches を実行する」順序を明示する。
  // worker-batches 単体で回す場合は依存を外す:
  //   npx playwright test -c e2e/playwright.config.ts e2e/worker-batches.spec.ts --no-deps
  projects: [
    { name: 'no-worker', testIgnore: /worker-batches\.spec\.ts/ },
    {
      name: 'worker',
      testMatch: /worker-batches\.spec\.ts/,
      dependencies: ['no-worker'],
    },
  ],
  globalSetup: './global-setup.ts',
  use: {
    baseURL: 'http://localhost:3101',
    trace: 'retain-on-failure',
  },
  webServer: {
    command: 'bin/rails server -p 3101 -e test',
    cwd: process.cwd(),
    url: 'http://localhost:3101/login',
    reuseExistingServer: false,
    timeout: 120_000,
    // バッチ進捗のリアルタイム配信（Action Cable）をプロセス間で届けるため、
    // E2E では test 環境でも Redis アダプタを使う（要: ローカル Redis 起動）
    env: {
      CABLE_ADAPTER: 'redis',
      REDIS_URL: process.env.REDIS_URL || 'redis://localhost:6379/0',
      TRACK_LOCATION_MOCK: '1',
      GEMINI_API_KEY: '',
    },
  },
})
