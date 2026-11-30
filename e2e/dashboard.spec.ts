import { test, expect, type Page } from '@playwright/test'
import { seed } from './helpers'

// 統計カードの数値（値の直後に単位が並ぶレイアウトなので、単位の直前の要素を引く）
const cardValue = (page: Page, suffix: string) =>
  page.locator(`xpath=//*[normalize-space(text())="${suffix}"]/preceding-sibling::*[1]`)

test.describe('ダッシュボード', () => {
  test('統計カードと直近の注文が表示される', async ({ page }) => {
    await page.goto('/')
    await expect(page.getByText('今月の注文件数')).toBeVisible()
    await expect(page.getByText('直近の注文')).toBeVisible()
    await expect(page.getByText(seed.orders.packed)).toBeVisible()
    await expect(page.getByText(seed.orders.pending)).toBeVisible()
  })

  // この spec は allocations / batches の後に実行されるが、それらは
  // 注文・商品・在庫の件数を変えないため、集計はシードの状態と一致する
  test('統計カードの数値とステータス内訳がシードデータと一致する', async ({ page }) => {
    await page.goto('/')
    // 統計カード: 商品4品目 / 在庫総数102個 / 今月の注文6件
    await expect(cardValue(page, '品目')).toHaveText('4')
    await expect(cardValue(page, '個')).toHaveText('102')
    await expect(cardValue(page, '件').first()).toHaveText('6')
    // 先月の注文は無いため比較ではなくその旨が表示される
    await expect(page.getByText('先月のデータがありません')).toBeVisible()
    // 出庫待ちカードの注記には未出荷の件数が入る
    await expect(page.getByText('未出荷は 3 件')).toBeVisible()

    // ステータス内訳: 未出荷3 / 引当済1 / 箱割り済2 / 出荷済0 / キャンセル0
    await expect(page.getByText('全 6 件')).toBeVisible()
    await expect(page.getByText('未出荷 3', { exact: true })).toBeVisible()
    await expect(page.getByText('引当済 1', { exact: true })).toBeVisible()
    await expect(page.getByText('箱割り済 2', { exact: true })).toBeVisible()
    await expect(page.getByText('出荷済 0', { exact: true })).toBeVisible()
    await expect(page.getByText('キャンセル 0', { exact: true })).toBeVisible()
  })
})
