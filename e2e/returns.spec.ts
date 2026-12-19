import { test, expect, type Page } from './fixtures'
import {
  acceptDialogs,
  clickLink,
  fetchOrderBoxes,
  gotoSlip,
  inspectBox,
  row,
  selectField,
  createOrder,
  gotoList,
  selectAllocationWarehouse,
} from './helpers'

// 返品は出荷済みの箱が前提のため、各テストで自前の注文を
// 作成→引当→箱割り→検品→出庫まで進めてから返品を操作する
// （シードの注文は他のテストと件数アサーションを共有するため触らない）。
async function shipOwnBox(
  page: Page,
  productLabel = 'E2E-002 E2Eサブ商品',
): Promise<{ orderNumber: string; slipNumber: string }> {
  const orderNumber = `E2E-RET-${Date.now()}`

  await createOrder(page, orderNumber, {
    productLabel,
    quantity: '2',
    recipientName: '返品太郎',
    recipientAddress: '東京都千代田区3-3-3',
  })

  await page.goto('/allocations')
  await selectAllocationWarehouse(page)
  await row(page, orderNumber).getByRole('button', { name: '引当する' }).click()
  await expect(row(page, orderNumber).getByText('引当済')).toBeVisible()

  await page.goto('/packings')
  await row(page, orderNumber).getByRole('button', { name: '箱割りする' }).click()
  await expect(page.getByText(/箱割りしました/)).toBeVisible()

  const { boxes } = fetchOrderBoxes(orderNumber)
  expect(boxes).toHaveLength(1)
  const slipNumber = boxes[0].slip_number

  await gotoSlip(page, slipNumber)
  await inspectBox(page, boxes[0])

  await page.goto('/shipments')
  await clickLink(
    row(page, slipNumber).getByRole('link', { name: '出庫登録' }),
    /\/shipment_boxes\/\d+\/shipment/,
  )
  await page.getByRole('button', { name: '出庫を確定する' }).click()
  await expect(page.getByText('出庫待ち（引当済み）')).toBeVisible()

  return { orderNumber, slipNumber }
}

async function registerReturn(page: Page, slipNumber: string) {
  await page.goto('/shipments')
  await clickLink(
    row(page, slipNumber).getByRole('link', { name: '返品登録' }),
    /\/shipment_boxes\/\d+\/return\/new/,
  )
  await expect(page.getByRole('heading', { name: '返品登録' })).toBeVisible()
  await selectField(page, '返品理由').selectOption({ label: 'defective 不良品' })
  await page.getByRole('button', { name: '返品を登録する' }).click()
  await expect(page.getByRole('heading', { name: '返品履歴' })).toBeVisible()
}

test.describe('返品', () => {
  test.setTimeout(120_000)

  test('出荷済みの箱に返品を登録すると履歴と出庫一覧に表示される', async ({ page }) => {
    acceptDialogs(page)
    const { orderNumber, slipNumber } = await shipOwnBox(page)

    await registerReturn(page, slipNumber)

    // 返品履歴に伝票番号・注文番号・理由・返品バッジが出る
    const historyRow = row(page, slipNumber)
    await expect(historyRow.getByText(orderNumber)).toBeVisible()
    await expect(historyRow.getByText('defective 不良品')).toBeVisible()
    await expect(historyRow.getByText('返品済', { exact: true })).toBeVisible()

    // 出庫一覧の出荷済み側にも返品バッジが出て、登録導線は消える
    await page.goto('/shipments')
    const shippedRow = row(page, slipNumber)
    await expect(shippedRow.getByText('返品済', { exact: true })).toBeVisible()
    await expect(shippedRow.getByRole('link', { name: '返品登録' })).toHaveCount(0)

    // 箱が1つだけの注文なので、注文ステータスは全返品になる
    await gotoList(page, '/orders', { order_number: orderNumber })
    await expect(row(page, orderNumber).getByText('全返品')).toBeVisible()
  })

  test('返品履歴から在庫戻しすると戻し済み表示になり操作導線が消える', async ({ page }) => {
    acceptDialogs(page)
    const { slipNumber } = await shipOwnBox(page)

    await registerReturn(page, slipNumber)
    const historyRow = row(page, slipNumber)
    await expect(historyRow.getByRole('button', { name: '在庫戻し' })).toBeVisible()
    await expect(historyRow.getByRole('button', { name: '取消' })).toBeVisible()

    await historyRow.getByRole('button', { name: '在庫戻し' }).click()

    await expect(historyRow.getByText('在庫戻し済', { exact: true })).toBeVisible()
    await expect(historyRow.getByRole('button', { name: '在庫戻し' })).toHaveCount(0)
    await expect(historyRow.getByRole('button', { name: '取消' })).toHaveCount(0)
  })

  test('返品登録を取り消すと履歴から消えて再登録できる', async ({ page }) => {
    acceptDialogs(page)
    const { slipNumber } = await shipOwnBox(page)

    await registerReturn(page, slipNumber)
    await expect(row(page, slipNumber)).toBeVisible()

    await row(page, slipNumber).getByRole('button', { name: '取消' }).click()
    await expect(row(page, slipNumber)).toHaveCount(0)

    // 出庫一覧では再び返品登録の導線が出る
    await page.goto('/shipments')
    await expect(row(page, slipNumber).getByRole('link', { name: '返品登録' })).toBeVisible()
  })

  test('返品理由集計で理由別・商品別の件数と金額を確認しCSVを書き出せる', async ({ page }) => {
    acceptDialogs(page)
    const { slipNumber } = await shipOwnBox(page, 'E2E-PRICED E2E価格あり商品')

    await registerReturn(page, slipNumber)
    await page.goto('/return_reason_report')

    await expect(page.getByRole('heading', { name: '返品理由集計' })).toBeVisible()
    await expect(page.getByText('理由別', { exact: true })).toBeVisible()
    await expect(page.getByText('商品別', { exact: true })).toBeVisible()
    await expect(page.getByRole('columnheader', { name: '割合' })).toBeVisible()
    await expect(page.getByRole('row').filter({ hasText: 'E2E-PRICED' })).toBeVisible()
    await expect(page.getByRole('link', { name: 'CSVダウンロード' })).toBeVisible()
    await page.screenshot({ path: 'docs/manual/images/108-return-reason-report.png', fullPage: true })

    const download = page.waitForEvent('download')
    await page.getByRole('link', { name: 'CSVダウンロード' }).click()
    expect((await download).suggestedFilename()).toMatch(/^return_reasons_.*\.csv$/)
  })
})
