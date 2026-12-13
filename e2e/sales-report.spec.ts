import { expect, test } from '@playwright/test'

test.describe('売上管理', () => {
  test('当月の売上集計を表示し、集計軸を切り替えられる', async ({ page }) => {
    await page.goto('/sales_report')
    await expect(page.getByRole('heading', { name: '売上管理' })).toBeVisible()
    await expect(page.getByRole('columnheader', { name: '税込金額（純額）' })).toBeVisible()
    // seed の売上2,200円と返品-1,100円の純額1,100円が合計に出る
    await expect(page.getByRole('cell', { name: '合計' })).toBeVisible()
    await expect(page.getByRole('cell', { name: '1,100円' }).first()).toBeVisible()

    await page.getByText('商品別', { exact: true }).click()
    await expect(page).toHaveURL(/group_by=product/)
    await expect(page.getByRole('cell', { name: /E2E通常商品/ })).toBeVisible()

    await page.getByText('顧客別', { exact: true }).click()
    await expect(page).toHaveURL(/group_by=customer/)
    await expect(page.getByRole('cell', { name: /E2E顧客/ })).toBeVisible()

    await expect(page.getByRole('link', { name: 'CSVダウンロード' })).toBeVisible()
  })
})
