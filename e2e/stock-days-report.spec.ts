import { expect, test } from '@playwright/test'

test.describe('在庫日数レポート', () => {
  test('レポートを開いて算出期間を切り替えられる', async ({ page }) => {
    await page.goto('/stock_days_report')
    await expect(page.getByRole('heading', { name: '在庫日数レポート' })).toBeVisible()
    await expect(page.getByRole('columnheader', { name: '在庫日数' })).toBeVisible()

    await page.getByRole('radiogroup').getByText('90日', { exact: true }).click()
    await expect(page).toHaveURL(/period_days=90/)
    await expect(page.getByRole('heading', { name: '在庫日数レポート' })).toBeVisible()
    await expect(page.getByRole('link', { name: 'CSVダウンロード' })).toBeVisible()
  })
})
