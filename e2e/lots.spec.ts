import { test, expect, type Page } from '@playwright/test'
import { acceptDialogs, field, row, selectField } from './helpers'

// ロット・賞味期限管理の E2E。
// 入庫確定で賞味期限を入れる → 在庫一覧にロット番号と賞味期限が出る →
// 廃棄で在庫が減る、を通しで確認する。
test.describe('ロット・賞味期限', () => {
  const createSupplier = async (page: Page, code: string, name: string) => {
    await page.goto('/suppliers')
    await page.getByRole('link', { name: '新規登録' }).click()
    await field(page, '仕入先コード').fill(code)
    await field(page, '名称').fill(name)
    await field(page, '住所').fill('東京都千代田区9-9-9')
    // 遷移直後の最初の入力はフォームの状態に反映されないことがあるため入れ直す
    await field(page, '仕入先コード').fill(code)
    await page.getByRole('button', { name: '登録する' }).click()
    await expect(row(page, code)).toBeVisible()
  }

  test('入庫確定で賞味期限を入れるとロットができ、在庫一覧から廃棄できる', async ({ page }) => {
    acceptDialogs(page)
    const suffix = Date.now() % 100000
    const supplierCode = `E2ELOTSUP${suffix}`
    const supplierName = `E2Eロット仕入先${suffix}`
    await createSupplier(page, supplierCode, supplierName)

    const productCode = `E2E-LOT-P-${Date.now()}`
    const productName = `E2Eロット商品${suffix}`
    await page.goto('/products')
    await page.getByRole('link', { name: '新規登録' }).click()
    await field(page, '商品コード').fill(productCode)
    await field(page, '商品名').fill(productName)
    await field(page, 'カテゴリ').fill('食品')
    await field(page, '重量（g）').fill('300')
    // 遷移直後の最初の入力はフォームの状態に反映されないことがあるため入れ直す
    await field(page, '商品コード').fill(productCode)
    await page.getByRole('button', { name: '登録する' }).click()
    await expect(row(page, productCode)).toBeVisible()

    const scheduleNumber = `E2E-LOT-${Date.now()}`
    await page.goto('/inbound_schedules')
    await page.getByRole('link', { name: '新規登録' }).click()
    await field(page, '入庫予定番号').fill(scheduleNumber)
    await selectField(page, '仕入先').selectOption({ label: `${supplierCode} ${supplierName}` })
    await selectField(page, '倉庫').selectOption({ label: 'E2EWH E2Eメイン倉庫' })
    await selectField(page, '商品').selectOption({ label: `${productCode} ${productName}` })
    await field(page, '個数').fill('6')
    await field(page, '入庫予定日').fill('2026-12-26')
    // 遷移直後の最初の入力はフォームの状態に反映されないことがあるため入れ直す
    await field(page, '入庫予定番号').fill(scheduleNumber)
    await page.getByRole('button', { name: '登録する' }).click()
    const created = row(page, scheduleNumber)
    await expect(created).toBeVisible()

    // 入庫確定: 棚と賞味期限を入れて確定する
    await created.getByRole('link', { name: '入庫確定' }).click()
    const shelfSelect = selectField(page, '入庫先の棚')
    await shelfSelect.selectOption({ label: 'E2EL E2E第1ロケーション / 棚001' })
    await shelfSelect.selectOption({ label: 'E2EL E2E第1ロケーション / 棚001' })
    await field(page, '賞味期限').fill('2027-03-31')
    await page.getByRole('button', { name: '入庫を確定する' }).click()
    const received = row(page, scheduleNumber)
    await expect(received).toBeVisible()
    await expect(received.getByText('入庫済', { exact: true })).toBeVisible()

    // 在庫一覧: ロット番号と賞味期限つきで6個できている
    await page.goto(`/stocks?code=${productCode}`)
    const stockRow = row(page, '棚001')
    await expect(stockRow).toContainText('6 個')
    await expect(stockRow).toContainText('ロット LOT-')
    await expect(stockRow).toContainText('賞味期限 2027-03-31')

    // 廃棄: 破損を理由に2個廃棄すると4個になる
    await stockRow.getByRole('link', { name: '廃棄' }).click()
    await selectField(page, '廃棄理由').selectOption({ label: 'damaged 破損' })
    await field(page, '廃棄数量').fill('2')
    // 遷移直後の最初の入力はフォームの状態に反映されないことがあるため入れ直す
    await field(page, '廃棄数量').fill('2')
    await page.getByRole('button', { name: '廃棄する' }).click()
    // 廃棄後は在庫一覧（無条件）へ戻るため、商品コードで絞り直して確認する
    await page.goto(`/stocks?code=${productCode}`)
    await expect(row(page, '2027-03-31')).toContainText('4 個')
  })
})
