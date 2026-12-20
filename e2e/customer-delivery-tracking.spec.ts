import { test, expect } from '@playwright/test'
import { seed } from './helpers'

test('顧客がログインせずに注文の配送状況を確認できる', async ({ page }) => {
  await page.goto('/customer_delivery_tracking')
  await expect(page.getByRole('heading', { name: '顧客向け配送状況' })).toBeVisible()
  await page.getByLabel('注文番号').fill(seed.customer_delivery_tracking.order_number)
  await page.getByRole('button', { name: '配送状況を検索' }).click()

  await expect(page.getByText(seed.customer_delivery_tracking.order_number)).toBeVisible()
  await expect(page.getByText('配送中', { exact: true })).toBeVisible()
  await expect(page.getByText('到着予定時間帯')).toBeVisible()
})
