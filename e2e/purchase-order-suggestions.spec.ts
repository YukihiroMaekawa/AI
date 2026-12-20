import { expect, test } from './fixtures'

test.describe('発注提案', () => {
  test('需要予測から仕入先別の下書き発注を登録できる', async ({ page }) => {
    await page.goto('/purchase_order_suggestions')
    await expect(page.getByRole('heading', { name: '発注提案' })).toBeVisible()
    await expect(page.getByText('E2E-FORECAST', { exact: true })).toBeVisible()
    await expect(page.getByText('実績なし（対象外）')).toBeVisible()
    await page.screenshot({
      path: 'docs/manual/images/115-purchase-order-suggestions.png',
      fullPage: true,
    })

    await page.getByLabel('納品先倉庫').selectOption({ label: 'E2EWH E2Eメイン倉庫' })
    await page.getByRole('button', { name: 'この内容で下書き発注を登録' }).click()
    await expect(page.getByText(/発注詳細（PO-/)).toBeVisible()
    await expect(page.getByText('E2E-SUP E2E仕入先')).toBeVisible()
    await expect(page.getByText('7', { exact: true })).toBeVisible()
    await expect(page.getByText('下書き', { exact: true })).toBeVisible()
  })
})
