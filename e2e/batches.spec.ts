import { test, expect } from '@playwright/test'
import { clickLink } from './helpers'

test.describe('バッチ管理', () => {
  test('バッチ一覧に一括処理の履歴が表示され、詳細を開ける', async ({ page }) => {
    await page.goto('/batch_runs')
    // allocations.spec / packings.spec / orders.spec が開始したバッチが並ぶ
    const batchRow = page.locator('tr', { hasText: '一括引当' }).first()
    await expect(batchRow).toBeVisible()
    await clickLink(batchRow.getByRole('link').first(), /\/batch_runs\/\d+/)
    await expect(page.getByText('一括引当', { exact: true })).toBeVisible()
    await expect(page.getByText(/対象 \d+ \//)).toBeVisible()
  })
})
