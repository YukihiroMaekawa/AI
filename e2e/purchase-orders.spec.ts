import { test, expect } from '@playwright/test'
import {
  acceptDialogs,
  clickLink,
  field,
  row,
  selectField,
  gotoList,
  uniqueSuffix,
} from './helpers'

// 発注の E2E（ハッピーパスのみ）: 登録→詳細で金額確認→発注済へ遷移→一覧表示。
test.describe('発注', () => {
  test('発注を登録して発注済にできる', async ({ page }) => {
    acceptDialogs(page)
    const suffix = uniqueSuffix()
    const supplierCode = `E2EPO${suffix}`
    const supplierName = `E2E発注仕入先${suffix}`

    // 仕入先を登録する
    await page.goto('/suppliers')
    await clickLink(page.getByRole('link', { name: '新規登録' }), '**/suppliers/new')
    await field(page, '仕入先コード').fill(supplierCode)
    await field(page, '名称').fill(supplierName)
    await page.getByRole('button', { name: '登録する' }).click()
    await expect(row(page, supplierCode)).toBeVisible()

    // 発注を登録する（2個 × 税抜1,000円 × 税率10% = 税込2,200円）
    await page.goto('/purchase_orders')
    await clickLink(page.getByRole('link', { name: '新規登録' }), '**/purchase_orders/new')
    await selectField(page, '発注先（仕入先）').selectOption({
      label: `${supplierCode} ${supplierName}`,
    })
    await selectField(page, '納品先倉庫').selectOption({ label: 'E2EWH E2Eメイン倉庫' })
    await selectField(page, '商品').selectOption({ label: 'E2E-001 E2E通常商品' })
    await field(page, '個数').fill('2')
    await field(page, '単価（税抜・円）').fill('1000')
    await page.getByRole('button', { name: '登録する' }).click()

    // 詳細画面で下書きと合計金額を確認する
    await expect(page.getByText(/発注詳細（PO-/)).toBeVisible()
    await expect(page.getByText('下書き', { exact: true })).toBeVisible()
    await expect(page.getByText('合計金額（税込）')).toBeVisible()
    await expect(page.getByText('2,200円').first()).toBeVisible()

    // 発注済へ遷移する
    await page.getByRole('button', { name: '発注する' }).click()
    await expect(page.getByText('発注済', { exact: true })).toBeVisible()

    // 一覧にも表示される
    await clickLink(page.getByRole('link', { name: '一覧に戻る' }), '**/purchase_orders')
    await gotoList(page, '/purchase_orders', { status: 'ordered' })
    await expect(row(page, supplierName)).toBeVisible()
    await expect(row(page, supplierName)).toContainText('発注済')
  })
})
