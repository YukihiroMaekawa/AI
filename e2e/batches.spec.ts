import { test, expect } from './fixtures'
import { clickLink, createOrder, selectAllocationWarehouse } from './helpers'

test.describe('バッチ管理', () => {
  // 他specが開始したバッチに依存せず、このテスト専用の注文を一括引当して
  // 自分でバッチを開始してから、一覧と詳細を確認する（単体実行でも通る）
  test('バッチ一覧に一括処理の履歴が表示され、詳細を開ける', async ({ page }) => {
    const orderNumber = `E2E-BATCH-${Date.now()}`
    await createOrder(page, orderNumber, {
      productLabel: 'E2E-002 E2Eサブ商品',
      recipientName: 'E2Eバッチ太郎',
      recipientAddress: '東京都千代田区1-1-1',
    })

    // 一括引当でバッチを開始する（開始後はバッチ詳細へ遷移する）
    await page.goto('/allocations')
    await selectAllocationWarehouse(page)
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
    // 対象件数は実行時に記録されるため、待機中は「-」表示
    await expect(page.getByText(/対象 - \//)).toBeVisible()
  })

  test('入金CSVの取り込み結果を詳細で確認できる', async ({ page }) => {
    await page.goto('/batch_runs')
    const batchRow = page.locator('tr', { hasText: '入金CSV取り込み' })
    await expect(batchRow).toBeVisible()
    await clickLink(batchRow.getByRole('link').first(), /\/batch_runs\/\d+/)

    await expect(page.getByText('bank_transfer/e2e.csv（2行目）')).toBeVisible()
    await expect(page.getByText('成功', { exact: true })).toBeVisible()
  })
})
