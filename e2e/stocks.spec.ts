import { test, expect } from '@playwright/test'
import { clickLink, field, selectField } from './helpers'

test.describe('在庫', () => {
  test('在庫一覧が倉庫・商品ごとに表示される', async ({ page }) => {
    await page.goto('/stocks')
    await expect(page.getByRole('heading', { name: /E2Eメイン倉庫/ }).first()).toBeVisible()
    await expect(page.getByRole('heading', { name: /E2E通常商品/ }).first()).toBeVisible()
    // 棚001の在庫30は全て引当済み（E2E-ORD-002の引当）
    await expect(page.getByText('（引当済 30 / 引当可能 0）')).toBeVisible()
  })

  test('在庫を登録できる', async ({ page }) => {
    await page.goto('/stocks')
    await clickLink(page.getByRole('link', { name: '在庫登録' }), '**/stocks/new')
    await selectField(page, '商品').selectOption({ label: 'E2E-002 E2Eサブ商品' })
    await page
      .getByLabel('棚', { exact: true })
      .selectOption({ label: 'E2EL E2E第1ロケーション / 棚001' })
    await field(page, '数量').fill('9')
    await page.getByRole('button', { name: '登録する' }).click()
    await expect(page.getByText('E2Eサブ商品')).toBeVisible()
  })

  test('在庫数を引当済み数未満には変更できない', async ({ page }) => {
    await page.goto('/stocks')
    const target = page.locator('tr', { hasText: '（引当済 30 /' })
    await clickLink(target.getByRole('link', { name: '数量編集' }), /\/stocks\/\d+\/edit/)
    await field(page, '数量').fill('5')
    await page.getByRole('button', { name: '更新する' }).click()
    await expect(page.getByText(/引当済み数（30）以上にしてください/)).toBeVisible()
  })
})
