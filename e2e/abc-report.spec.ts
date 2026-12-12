import { expect, test } from '@playwright/test'

test.describe('ABC分析', () => {
  test('レポートを開いて算出期間を切り替えられる', async ({ page }) => {
    await page.goto('/abc_report')
    await expect(page.getByRole('heading', { name: 'ABC分析' })).toBeVisible()
    await expect(page.getByRole('columnheader', { name: '分類' })).toBeVisible()
    await expect(page.getByRole('columnheader', { name: '移動提案' })).toBeVisible()

    await page.getByText('30日', { exact: true }).click()
    await expect(page).toHaveURL(/period_days=30/)
    await expect(page.getByRole('heading', { name: 'ABC分析' })).toBeVisible()
    await expect(page.getByRole('link', { name: 'CSVダウンロード' })).toBeVisible()
  })

  test('ロケーションに優先順位を設定できる', async ({ page }) => {
    await page.goto('/locations/new')
    await expect(page.getByLabel(/優先順位/)).toBeVisible()
  })
})
