import { test, expect } from './fixtures'
import { selectField } from './helpers'

test.describe('棚卸し', () => {
  test('倉庫単位で開始し、実数を入力して確定できる', async ({ page }) => {
    page.on('dialog', (dialog) => dialog.accept())

    await page.goto('/stocktakings')
    await selectField(page, '倉庫').first().selectOption({ label: 'E2ESUB E2Eサブ倉庫' })
    await page.getByRole('button', { name: '棚卸しを開始' }).click()
    await page.waitForURL('**/stocktakings/*')
    await expect(page.getByText('棚卸し中')).toBeVisible()

    // 全明細に帳簿数どおりの実数を入れ、1件目だけ1個少なくして差異を作る
    const rows = page.locator('tbody tr')
    const rowCount = await rows.count()
    expect(rowCount).toBeGreaterThan(0)
    for (let i = 0; i < rowCount; i++) {
      const row = rows.nth(i)
      const bookQuantity = Number(await row.locator('td').nth(3).innerText())
      const counted = i === 0 ? bookQuantity - 1 : bookQuantity
      await row.locator('input').fill(String(counted))
    }

    await page.getByRole('button', { name: '実数を保存' }).click()
    await expect(rows.first().locator('td').nth(6)).toHaveText('-1')

    await page.getByRole('button', { name: '確定する' }).click()
    await expect(page.getByText('確定済み')).toBeVisible()

    // 在庫移動台帳にも「棚卸し」として記録される
    await page.goto('/stock_movements?kind=stocktaking')
    await expect(page.getByText('棚卸し', { exact: true }).first()).toBeVisible()
  })
})
