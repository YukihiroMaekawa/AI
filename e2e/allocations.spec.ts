import { test, expect } from './fixtures'
import { acceptDialogs, clickLink, row, seed, selectAllocationWarehouse } from './helpers'

test.describe('在庫引当', () => {
  test('個別引当して取り消せる', async ({ page }) => {
    acceptDialogs(page)
    await page.goto('/allocations')
    await selectAllocationWarehouse(page)

    const target = row(page, seed.orders.pending)
    await expect(target.getByText('未出荷')).toBeVisible()
    await target.getByRole('button', { name: '引当する' }).click()
    await expect(row(page, seed.orders.pending).getByText('引当済')).toBeVisible()

    await row(page, seed.orders.pending).getByRole('button', { name: '引当取消' }).click()
    await expect(row(page, seed.orders.pending).getByText('未出荷')).toBeVisible()
  })

  test('一括引当はバッチとして開始される', async ({ page }) => {
    await page.goto('/allocations')
    await selectAllocationWarehouse(page)
    await page.getByRole('checkbox', { name: `${seed.orders.pending_bulk} を選択` }).check()
    await page.getByRole('button', { name: /選択した1件を一括引当/ }).click()
    // redirect の notice が flash として画面上部に表示される
    await expect(page.getByText('一括引当をバッチで開始しました')).toBeVisible()
    await expect(page.getByText('一括引当', { exact: true })).toBeVisible()
    // バッチが開始されたことだけを見る（ワーカー稼働状況で状態は変わる。
    // 完了まで進むことは worker-batches.spec.ts が担保する）
    await expect(page.getByText(/待機中|処理中|完了/).first()).toBeVisible()
  })

  test('引当プレビューで明細と倉庫が確認できる', async ({ page }) => {
    await page.goto('/allocations')
    const target = row(page, seed.orders.pending)
    await clickLink(target.getByRole('link', { name: 'プレビュー' }), /\/orders\/\d+\/allocation/)
    await expect(page.getByRole('heading', { name: '在庫引当' })).toBeVisible()
    await expect(page.getByText('E2E-001 E2E通常商品').first()).toBeVisible()
  })
})
