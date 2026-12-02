import { test, expect } from '@playwright/test'
import { acceptDialogs, clickLink, row, seed, selectField } from './helpers'

test.describe('在庫引当', () => {
  test('個別引当して取り消せる', async ({ page }) => {
    acceptDialogs(page)
    await page.goto('/allocations')
    await selectField(page, '引当倉庫').selectOption({ label: 'E2EWH E2Eメイン倉庫' })

    const target = row(page, seed.orders.pending)
    await expect(target.getByText('未出荷')).toBeVisible()
    await target.getByRole('button', { name: '引当する' }).click()
    await expect(row(page, seed.orders.pending).getByText('引当済')).toBeVisible()

    await row(page, seed.orders.pending).getByRole('button', { name: '引当取消' }).click()
    await expect(row(page, seed.orders.pending).getByText('未出荷')).toBeVisible()
  })

  test('一括引当はバッチとして開始される', async ({ page }) => {
    await page.goto('/allocations')
    await selectField(page, '引当倉庫').selectOption({ label: 'E2EWH E2Eメイン倉庫' })
    await page.getByRole('checkbox', { name: `${seed.orders.pending_bulk} を選択` }).check()
    await page.getByRole('button', { name: /選択した1件を一括引当/ }).click()
    await expect(page.getByText('一括引当', { exact: true })).toBeVisible()
    await expect(page.getByText(/待機中|処理中/).first()).toBeVisible()
  })

  test('引当プレビューで明細と倉庫が確認できる', async ({ page }) => {
    await page.goto('/allocations')
    const target = row(page, seed.orders.pending)
    await clickLink(target.getByRole('link', { name: 'プレビュー' }), /\/orders\/\d+\/allocation/)
    await expect(page.getByRole('heading', { name: '在庫引当' })).toBeVisible()
    await expect(page.getByText('E2E-001 E2E通常商品').first()).toBeVisible()
  })

  test('在庫不足の注文は引当できず、不足のエラーメッセージが表示される', async ({ page }) => {
    await page.goto('/allocations')
    await selectField(page, '引当倉庫').selectOption({ label: 'E2EWH E2Eメイン倉庫' })

    // 一覧では「不足」バッジが出て、引当ボタンが無効化されている
    const target = row(page, seed.orders.insufficient)
    await expect(target.getByText('不足', { exact: true })).toBeVisible()
    await expect(target.getByRole('button', { name: '引当する' })).toBeDisabled()

    // プレビュー画面でも在庫不足のエラーメッセージが表示され、確定できない
    await clickLink(target.getByRole('link', { name: 'プレビュー' }), /\/orders\/\d+\/allocation/)
    await expect(page.getByText(/在庫が不足しています。必要数 999 に対して/)).toBeVisible()
    await expect(page.getByRole('button', { name: '引当を確定する' })).toBeDisabled()

    // 引当は作成されず、注文は未出荷のまま
    await page.goto('/orders')
    await expect(row(page, seed.orders.insufficient).getByText('未出荷')).toBeVisible()
  })
})
