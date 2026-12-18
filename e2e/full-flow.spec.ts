import { test, expect } from './fixtures'
import {
  acceptDialogs,
  clickLink,
  fetchOrderBoxes,
  field,
  gotoSlip,
  inspectBox,
  row,
  selectField,
  dateAfter,
  selectAllocationWarehouse,
} from './helpers'

// 業務フロー全体をブラウザ操作だけで通すシナリオ。
// 注文作成→引当→箱割り→伝票出力→検品→出庫という画面のつながり
// （遷移・表示・状態変化）を検証する。状態遷移そのものの正しさは
// Rails 統合テスト（business_flow_test）でも担保しているが、
// 画面側の配線（ボタンの有効化・リンク・表示の追随）はここでしか検出できない。
test.describe('業務フロー通し（ブラウザ経由）', () => {
  test.setTimeout(120_000)

  test('注文作成から出庫まで画面操作で完結する', async ({ page }) => {
    acceptDialogs(page)
    const orderNumber = `E2E-FLOW-${Date.now()}`

    // 1. 注文作成（E2E-002 を2個）
    await page.goto('/orders')
    await clickLink(page.getByRole('link', { name: '新規登録' }), '**/orders/new')
    await field(page, '注文番号').fill(orderNumber)
    await selectField(page, '顧客').selectOption({ index: 1 })
    await selectField(page, '販売用商品CD').selectOption({ label: 'E2E-002 E2Eサブ商品' })
    await field(page, '個数').fill('2')
    await field(page, '出荷先名').fill('フロー太郎')
    await field(page, '出荷先住所').fill('東京都千代田区2-2-2')
    await field(page, '配送予定日').fill(dateAfter(14))
    await selectField(page, '支払い方法').selectOption({ label: 'クレジットカード' })
    await page.getByRole('button', { name: '登録する' }).click()
    await expect(row(page, orderNumber).getByText('未出荷')).toBeVisible()

    // 2. 在庫引当（メイン倉庫を指定して個別引当）
    await page.goto('/allocations')
    await selectAllocationWarehouse(page)
    await row(page, orderNumber).getByRole('button', { name: '引当する' }).click()
    await expect(row(page, orderNumber).getByText('引当済')).toBeVisible()

    // 3. 箱割り（容積率なしの商品なので通常便1箱になる）
    await page.goto('/packings')
    await row(page, orderNumber).getByRole('button', { name: '箱割りする' }).click()
    await expect(page.getByText(/箱割りしました/)).toBeVisible()
    const packedRow = row(page, orderNumber)
    await expect(packedRow.getByText('箱割り済').first()).toBeVisible()
    const slipLink = packedRow.getByRole('link', { name: /DSP-/ }).first()
    await expect(slipLink).toBeVisible()
    const slipNumber = (await slipLink.textContent())!.trim()

    // 検品用 QR ペイロードと箱割り番号をテスト用 DB から取得する
    const { packing_run_id, boxes } = fetchOrderBoxes(orderNumber)
    expect(boxes).toHaveLength(1)
    expect(boxes[0].slip_number).toBe(slipNumber)
    expect(boxes[0].delivery_type).toBe('normal')

    // 4. 伝票出力（この箱割り番号の run を選び、出力バッチを開始する）
    await page.goto('/slip_exports')
    const runRow = page.locator('tr', {
      has: page.getByRole('checkbox', { name: `箱割り番号 ${packing_run_id} を選択` }),
    })
    await expect(runRow.getByText('未出力')).toBeVisible()
    await runRow.getByRole('button', { name: '出力' }).click()
    // バッチが開始されたことだけを見る（ワーカー稼働状況で状態は変わる。
    // 完了まで進むことは worker-batches.spec.ts が担保する）
    await expect(page.getByRole('heading', { name: /バッチ詳細/ })).toBeVisible()
    await expect(page.locator('main').getByText('伝票出力', { exact: true })).toBeVisible()
    await expect(page.getByText(/待機中|処理中|完了/).first()).toBeVisible()
    await expect(page.getByText(/対象 1 \//)).toBeVisible()

    // 5. 検品（伝票 QR＋棚 QR の手入力フォールバックで照合する）
    await gotoSlip(page, slipNumber)
    await inspectBox(page, boxes[0])

    // 6. 出庫（検品済みの箱だけが出庫できる）
    await page.goto('/shipments')
    await clickLink(
      row(page, slipNumber).getByRole('link', { name: '出庫登録' }),
      /\/shipment_boxes\/\d+\/shipment/,
    )
    await page.getByRole('button', { name: '出庫を確定する' }).click()
    await expect(page.getByText('出庫待ち（引当済み）')).toBeVisible()
    // 出庫した箱は出庫待ちから消え、出荷済み・返品済み（最近20件）の一覧に移る
    const waitingTable = page.locator(
      'xpath=//*[normalize-space(text())="出庫待ち（引当済み）"]/following::table[1]',
    )
    await expect(waitingTable.getByText(slipNumber)).toHaveCount(0)
    const shippedTable = page.locator(
      'xpath=//*[normalize-space(text())="出荷済み・返品済み（最近20件）"]/following::table[1]',
    )
    await expect(shippedTable.getByText(slipNumber)).toBeVisible()

    // 7. 全箱出庫で注文は出荷済になる
    await page.goto('/orders')
    await expect(row(page, orderNumber).getByText('出荷済')).toBeVisible()
  })
})
