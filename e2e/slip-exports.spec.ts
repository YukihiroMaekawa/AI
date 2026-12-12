import { test, expect, type Page } from '@playwright/test'
import { clickLink, fetchOrderBoxes, field, row, selectField, dateAfter } from './helpers'

// 箱割り番号の行（チェックボックスの aria-label で特定する）
const runRow = (page: Page, id: number) =>
  page.locator('tr', {
    has: page.getByRole('checkbox', { name: `箱割り番号 ${id} を選択` }),
  })

// このテスト専用の注文を作り、引当・箱割りまで進めて未出力の箱割り番号を得る。
// seed の run は他specや前回実行の残存ワーカーで出力済みになりうるため使わない。
// 自分で作った run は新しい順の1ページ目に来るので、ページネーションでも
// 押し出されない
async function createUnexportedRun(page: Page): Promise<{ id: number; boxesCount: number }> {
  const orderNumber = `E2E-SLIP-${Date.now()}`
  await page.goto('/orders')
  await clickLink(page.getByRole('link', { name: '新規登録' }), '**/orders/new')
  await field(page, '注文番号').fill(orderNumber)
  await selectField(page, '商品').selectOption({ label: 'E2E-002 E2Eサブ商品' })
  await field(page, '個数').fill('1')
  await field(page, '出荷先名').fill('E2E伝票太郎')
  await field(page, '出荷先住所').fill('東京都千代田区1-1-1')
  await field(page, '配送予定日').fill(dateAfter(14))
  await page.getByRole('button', { name: '登録する' }).click()
  await expect(row(page, orderNumber)).toBeVisible()

  await page.goto('/allocations')
  await selectField(page, '引当倉庫').selectOption({ label: 'E2EWH E2Eメイン倉庫' })
  await row(page, orderNumber).getByRole('button', { name: '引当する' }).click()
  await expect(row(page, orderNumber).getByText('引当済')).toBeVisible()

  await page.goto('/packings')
  await row(page, orderNumber).getByRole('button', { name: '箱割りする' }).click()
  await expect(row(page, orderNumber).getByText('箱割り済').first()).toBeVisible()

  const { packing_run_id, boxes } = fetchOrderBoxes(orderNumber)
  return { id: packing_run_id, boxesCount: boxes.length }
}

test.describe('伝票出力', () => {
  test('箱割り番号の一覧に伝票数と未出力が表示される', async ({ page }) => {
    const run = await createUnexportedRun(page)

    await page.goto('/slip_exports')
    await expect(page.getByRole('heading', { name: '伝票出力' })).toBeVisible()

    const r = runRow(page, run.id)
    await expect(r).toBeVisible()
    await expect(r.getByText('未出力')).toBeVisible()
    await expect(r.getByRole('cell').nth(2)).toHaveText(String(run.boxesCount))
  })

  test('ピッキングリストを開いて棚順の集計が見える', async ({ page }) => {
    const run = await createUnexportedRun(page)

    await page.goto('/slip_exports')
    await clickLink(
      runRow(page, run.id).getByRole('link', { name: 'ピッキングリスト' }),
      `/slip_exports/${run.id}/picking_list`,
    )

    await expect(page.getByRole('heading', { name: 'ピッキングリスト' })).toBeVisible()
    await expect(page.getByText(new RegExp(`箱割り番号 ${run.id}`))).toBeVisible()
    // 棚・商品・合計数量・伝票内訳の列と、集計行が表示される
    await expect(page.getByRole('columnheader', { name: '棚' })).toBeVisible()
    await expect(page.getByRole('columnheader', { name: '伝票内訳' })).toBeVisible()
    await expect(page.locator('tbody tr').first()).toBeVisible()
    await expect(page.getByRole('link', { name: 'PDFをダウンロード' })).toBeVisible()
  })

  test('出力ボタンで伝票出力バッチが開始される', async ({ page }) => {
    const run = await createUnexportedRun(page)

    await page.goto('/slip_exports')
    await runRow(page, run.id).getByRole('button', { name: '出力' }).click()

    // バッチ詳細へ遷移し、種別「伝票出力」のバッチが開始される。
    // ワーカーの稼働状況で状態は変わるため、開始されたことだけを見る
    // （完了まで進むことは worker-batches.spec.ts が担保する）
    await expect(page.getByRole('heading', { name: /バッチ詳細/ })).toBeVisible()
    await expect(page.locator('main').getByText('伝票出力', { exact: true })).toBeVisible()
    await expect(page.getByText(/待機中|処理中|完了/).first()).toBeVisible()
    await expect(page.getByText(/対象 1 \//)).toBeVisible()
  })
})
