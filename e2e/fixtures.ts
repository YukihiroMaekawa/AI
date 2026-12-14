import { test as base, expect } from '@playwright/test'

// 全spec共通のログイン済み test。画面はログイン必須のため、
// 各テストの前に管理者（e2e/seed.rb が作る admin）でログインする。
// 未ログイン状態を検証する spec（auth.spec.ts）は @playwright/test を直接使う
export const test = base.extend<{ loginAsAdmin: void }>({
  loginAsAdmin: [
    async ({ page }, use) => {
      await page.goto('/login')
      await page.getByLabel('メールアドレス').fill('admin@example.com')
      await page.getByLabel('パスワード', { exact: true }).fill('admin1234')
      await page.getByRole('button', { name: 'ログイン' }).click()
      await page.waitForURL('**/')
      await use()
    },
    { auto: true },
  ],
})

export { expect }

export type { Page } from '@playwright/test'
