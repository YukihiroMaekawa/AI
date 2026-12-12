import { test, expect, type Page } from '@playwright/test'
import {
  acceptDialogs,
  clickLink,
  field,
  row,
  selectField,
  dateAfter,
  createProduct,
  gotoList,
  uniqueSuffix,
} from './helpers'

// ロット・賞味期限管理の E2E。
// 入庫確定で賞味期限を入れる → 在庫一覧にロット番号と賞味期限が出る →
// 廃棄で在庫が減る、を通しで確認する。
test.describe('ロット・賞味期限', () => {
  const createSupplier = async (page: Page, code: string, name: string) => {
    await page.goto('/suppliers')
    await clickLink(page.getByRole('link', { name: '新規登録' }), '**/suppliers/new')
    await field(page, '仕入先コード').fill(code)
    await field(page, '名称').fill(name)
    await field(page, '住所').fill('東京都千代田区9-9-9')
    await page.getByRole('button', { name: '登録する' }).click()
    await expect(row(page, code)).toBeVisible()
  }

  test('入庫確定で賞味期限を入れるとロットができ、在庫一覧から廃棄できる', async ({ page }) => {
    acceptDialogs(page)
    const suffix = uniqueSuffix()
    const supplierCode = `E2ELOTSUP${suffix}`
    const supplierName = `E2Eロット仕入先${suffix}`
    await createSupplier(page, supplierCode, supplierName)

    const productCode = `E2E-LOT-P-${Date.now()}`
    const productName = `E2Eロット商品${suffix}`
    await createProduct(page, productCode, productName)

    const scheduleNumber = `E2E-LOT-${Date.now()}`
    const expiryDate = dateAfter(90)
    await page.goto('/inbound_schedules')
    await clickLink(page.getByRole('link', { name: '新規登録' }), '**/inbound_schedules/new')
    await field(page, '入庫予定番号').fill(scheduleNumber)
    await selectField(page, '仕入先').selectOption({ label: `${supplierCode} ${supplierName}` })
    await selectField(page, '倉庫').selectOption({ label: 'E2EWH E2Eメイン倉庫' })
    await selectField(page, '商品').selectOption({ label: `${productCode} ${productName}` })
    await field(page, '個数').fill('6')
    await field(page, '入庫予定日').fill(dateAfter(14))
    await page.getByRole('button', { name: '登録する' }).click()
    await page.waitForURL('**/inbound_schedules')
    await gotoList(page, '/inbound_schedules', { schedule_number: scheduleNumber })
    const created = row(page, scheduleNumber)
    await expect(created).toBeVisible()

    // 入庫確定: 棚と賞味期限を入れて確定する
    await clickLink(
      created.getByRole('link', { name: '入庫確定' }),
      /\/inbound_schedules\/\d+\/receiving/,
    )
    const shelfSelect = selectField(page, `入庫先の棚（${productCode} ${productName}）`)
    await shelfSelect.selectOption({ label: 'E2EL E2E第1ロケーション / 棚001' })
    await field(page, `賞味期限（${productCode} ${productName}）`).fill(expiryDate)
    await page.getByRole('button', { name: '入庫を確定する' }).click()
    // 確定のPOST完了（一覧への遷移）を待ってから絞り込み直す。
    // 待たずに goto すると送信が中断され、入庫確定が実行されない
    await page.waitForURL('**/inbound_schedules')
    await gotoList(page, '/inbound_schedules', { schedule_number: scheduleNumber })
    const received = row(page, scheduleNumber)
    await expect(received).toBeVisible()
    await expect(received.getByText('入庫済', { exact: true })).toBeVisible()

    // 在庫一覧: ロット番号と賞味期限つきで6個できている
    await page.goto(`/stocks?code=${productCode}`)
    const stockRow = row(page, '棚001')
    await expect(stockRow).toContainText('6 個')
    await expect(stockRow).toContainText('ロット LOT-')
    await expect(stockRow).toContainText(`賞味期限 ${expiryDate}`)

    // 廃棄: 破損を理由に2個廃棄すると4個になる
    await clickLink(stockRow.getByRole('link', { name: '廃棄' }), /\/stocks\/\d+\/disposal\/new/)
    await selectField(page, '廃棄理由').selectOption({ label: 'damaged 破損' })
    await field(page, '廃棄数量').fill('2')
    await page.getByRole('button', { name: '廃棄する' }).click()
    // 送信（Inertia の非同期POST）が完了して在庫一覧へ戻るまで待つ。
    // 待たずに goto すると送信リクエストが中断され、廃棄が実行されない
    await page.waitForURL('**/stocks')
    // 廃棄後は在庫一覧（無条件）へ戻るため、商品コードで絞り直して確認する
    await page.goto(`/stocks?code=${productCode}`)
    await expect(row(page, expiryDate)).toContainText('4 個')
  })
})
