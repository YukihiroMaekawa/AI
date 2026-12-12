import { expect, test } from '@playwright/test'

test.describe('滞留在庫レポート', () => {
  test('レポートを開いてしきい値を切り替えられる', async ({ page }) => {
    await page.goto('/stagnant_stock_report')
    await expect(page.getByRole('heading', { name: '滞留在庫レポート' })).toBeVisible()

    await page.getByText('90日以上', { exact: true }).click()
    await expect(page).toHaveURL(/threshold_days=90/)
    await expect(page.getByRole('heading', { name: '滞留在庫レポート' })).toBeVisible()
    await expect(page.getByRole('link', { name: 'CSVダウンロード' })).toBeVisible()
  })
})
