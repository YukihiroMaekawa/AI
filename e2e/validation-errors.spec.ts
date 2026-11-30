import { test, expect } from '@playwright/test'
import { field, row, seed, selectField } from './helpers'

// フォームのバリデーションエラーが画面に表示され、
// 不正なデータが登録されないことを確認する。
// （在庫不足で引当できないケースは allocations.spec.ts、
//   在庫数の下限ガードは stocks.spec.ts が担当する）
test.describe('バリデーションエラー表示', () => {
  test('注文番号が重複する注文は登録できずエラーが表示される', async ({ page }) => {
    await page.goto('/orders')
    await page.getByRole('link', { name: '新規登録' }).click()
    await field(page, '注文番号').fill(seed.orders.pending)
    await selectField(page, '商品').selectOption({ label: 'E2E-001 E2E通常商品' })
    await field(page, '個数').fill('1')
    await field(page, '出荷先名').fill('E2E花子')
    await field(page, '出荷先住所').fill('大阪府大阪市1-1-1')
    await field(page, '配送予定日').fill('2026-12-26')
    // 遷移直後の最初の入力はフォームの状態に反映されないことがあるため入れ直す
    await field(page, '注文番号').fill(seed.orders.pending)
    await page.getByRole('button', { name: '登録する' }).click()

    // フォームに戻され、注文番号の重複エラーが表示される
    await expect(page.getByText('Order number has already been taken')).toBeVisible()
    await expect(page.getByRole('button', { name: '登録する' })).toBeVisible()

    // 重複した注文は増えていない（検索結果はシードの1件だけ）
    await page.goto('/orders')
    await field(page, '注文番号').fill(seed.orders.pending)
    await page.getByRole('button', { name: '検索' }).click()
    await expect(page.locator('tbody tr')).toHaveCount(1)
  })

  test('必須項目が空の注文は登録できずエラーが表示される', async ({ page }) => {
    const orderNumber = `E2E-ERR-${Date.now()}`
    await page.goto('/orders')
    await page.getByRole('link', { name: '新規登録' }).click()
    await field(page, '注文番号').fill(orderNumber)
    await selectField(page, '商品').selectOption({ label: 'E2E-001 E2E通常商品' })
    await field(page, '個数').fill('1')
    // 出荷先名・出荷先住所・配送予定日を空のまま送信する
    // （注文番号だけは、遷移直後の入力が反映されないケースに備えて入れ直す）
    await field(page, '注文番号').fill(orderNumber)
    await page.getByRole('button', { name: '登録する' }).click()

    await expect(page.getByText("Recipient name can't be blank")).toBeVisible()
    await expect(page.getByText("Recipient address can't be blank")).toBeVisible()
    await expect(page.getByText("Delivery date can't be blank")).toBeVisible()

    // 注文は作られていない
    await page.goto('/orders')
    await expect(row(page, orderNumber)).toHaveCount(0)
  })

  test('商品コードが重複する商品は登録できずエラーが表示される', async ({ page }) => {
    await page.goto('/products')
    await page.getByRole('link', { name: '新規登録' }).click()
    await field(page, '商品コード').fill('E2E-001')
    await field(page, '商品名').fill('E2E重複テスト商品')
    await field(page, 'カテゴリ').fill('食品')
    await field(page, '重量（g）').fill('100')
    // 遷移直後の最初の入力はフォームの状態に反映されないことがあるため入れ直す
    await field(page, '商品コード').fill('E2E-001')
    await page.getByRole('button', { name: '登録する' }).click()

    await expect(page.getByText('Code has already been taken')).toBeVisible()
    await expect(page.getByRole('button', { name: '登録する' })).toBeVisible()

    // 重複した商品は増えていない（検索結果はシードの1件だけ）
    await page.goto('/products')
    await field(page, '商品コード').fill('E2E-001')
    await page.getByRole('button', { name: '検索' }).click()
    await expect(page.locator('tbody tr')).toHaveCount(1)
  })
})
