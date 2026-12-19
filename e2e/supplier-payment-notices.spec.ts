import { test, expect } from './fixtures'
import { clickLink, selectField } from './helpers'

test.describe('請求管理（支払い通知）', () => {
  test('締め日で区切った期間の仕入れを集計して支払い通知を発行できる', async ({ page }) => {
    page.on('dialog', (dialog) => dialog.accept())

    const now = new Date()
    const prevMonth = new Date(now.getFullYear(), now.getMonth() - 1, 1)
    const targetMonth = `${prevMonth.getFullYear()}-${String(prevMonth.getMonth() + 1).padStart(2, '0')}`

    await page.goto('/supplier_payment_notices')
    await page.getByLabel('対象月（締め日が属する月）').first().fill(targetMonth)
    await selectField(page, '仕入先')
      .first()
      .selectOption({ label: 'E2E-SUP E2E仕入先（締め日: 20日）' })
    await page.getByRole('button', { name: '支払い通知を発行' }).click()

    await expect(page.getByText(/支払い通知を1件発行しました/)).toBeVisible()
    await expect(page.getByText('2,200円').first()).toBeVisible()

    await clickLink(
      page.getByRole('link', { name: '開く' }).first(),
      '**/supplier_payment_notices/*',
    )
    await expect(page.getByText('発行済み')).toBeVisible()
    await expect(page.getByText(/支払金額（税込）: 2,200円/)).toBeVisible()
    await expect(page.getByText('税率別内訳')).toBeVisible()
  })
})
