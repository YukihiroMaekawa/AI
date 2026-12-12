import { test, expect } from '@playwright/test'
import { clickLink, field, row, selectField, dateAfter } from './helpers'

test.describe('バッチ管理', () => {
  // 他specが開始したバッチに依存せず、このテスト専用の注文を一括引当して
  // 自分でバッチを開始してから、一覧と詳細を確認する（単体実行でも通る）
  test('バッチ一覧に一括処理の履歴が表示され、詳細を開ける', async ({ page }) => {
    const orderNumber = `E2E-BATCH-${Date.now()}`
    await page.goto('/orders')
    await clickLink(page.getByRole('link', { name: '新規登録' }), '**/orders/new')
    await field(page, '注文番号').fill(orderNumber)
    await selectField(page, '商品').selectOption({ label: 'E2E-002 E2Eサブ商品' })
    await field(page, '個数').fill('1')
    await field(page, '出荷先名').fill('E2Eバッチ太郎')
    await field(page, '出荷先住所').fill('東京都千代田区1-1-1')
    await field(page, '配送予定日').fill(dateAfter(14))
    await page.getByRole('button', { name: '登録する' }).click()
    await expect(row(page, orderNumber)).toBeVisible()

    // 一括引当でバッチを開始する（開始後はバッチ詳細へ遷移する）
    await page.goto('/allocations')
    await selectField(page, '引当倉庫').selectOption({ label: 'E2EWH E2Eメイン倉庫' })
    await page.getByRole('checkbox', { name: `${orderNumber} を選択` }).check()
    await page.getByRole('button', { name: /選択した1件を一括引当/ }).click()
    await expect(page.getByText('一括引当', { exact: true })).toBeVisible()
    const batchId = page.url().match(/\/batch_runs\/(\d+)/)?.[1]
    expect(batchId).toBeTruthy()

    // 一覧に開始したバッチが並び、IDセルで特定して詳細を開ける
    // （開始直後のバッチは新しい順の1ページ目に来る）
    await page.goto('/batch_runs')
    const batchRow = page.locator('tr', {
      has: page.getByRole('cell', { name: `#${batchId}`, exact: true }),
    })
    await expect(batchRow).toBeVisible()
    await expect(batchRow).toContainText('一括引当')
    await clickLink(batchRow.getByRole('link').first(), /\/batch_runs\/\d+/)
    await expect(page.getByText('一括引当', { exact: true })).toBeVisible()
    await expect(page.getByText(/対象 1 \//)).toBeVisible()
  })
})
