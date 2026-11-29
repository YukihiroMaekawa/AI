import { test, expect } from '@playwright/test'
import { seed } from './helpers'

test.describe('ダッシュボード', () => {
  test('統計カードと直近の注文が表示される', async ({ page }) => {
    await page.goto('/')
    await expect(page.getByText('今月の注文件数')).toBeVisible()
    await expect(page.getByText('直近の注文')).toBeVisible()
    await expect(page.getByText(seed.orders.packed)).toBeVisible()
    await expect(page.getByText(seed.orders.pending)).toBeVisible()
  })
})
