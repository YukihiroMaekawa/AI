import { test, expect } from '@playwright/test'
import { acceptDialogs, row, seed } from './helpers'

test.describe('箱割り', () => {
  test('個別に箱割りすると伝票リンクが表示され、取り消せる', async ({ page }) => {
    acceptDialogs(page)
    await page.goto('/packings')
    const target = row(page, seed.orders.allocated)
    await expect(target.getByText('引当済')).toBeVisible()
    await target.getByRole('button', { name: '箱割りする' }).click()

    await expect(page.getByText(/箱割りしました/)).toBeVisible()
    const packed = row(page, seed.orders.allocated)
    await expect(packed.getByText('箱割り済').first()).toBeVisible()
    await expect(packed.getByRole('link', { name: /DSP-/ }).first()).toBeVisible()

    await packed.getByRole('button', { name: '箱割り取消' }).click()
    await expect(row(page, seed.orders.allocated).getByText('引当済')).toBeVisible()
  })

  test('一括箱割りはバッチとして開始される', async ({ page }) => {
    await page.goto('/packings')
    await page.getByRole('checkbox', { name: `${seed.orders.allocated} を選択` }).check()
    await page.getByRole('button', { name: /選択した1件を一括箱割り/ }).click()
    await expect(page.getByText('一括箱割り', { exact: true })).toBeVisible()
    // バッチが開始されたことだけを見る（ワーカー稼働状況で状態は変わる。
    // 完了まで進むことは worker-batches.spec.ts が担保する）
    await expect(page.getByText(/待機中|処理中|完了/).first()).toBeVisible()
  })
})
