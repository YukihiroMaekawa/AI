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

// 仕入先マスターと入庫予定（登録〜編集〜削除）の E2E。
// 入庫予定は仕入先マスターを参照するため、仕入先の登録から通しで確認する。
test.describe('入庫予定', () => {
  const createSupplier = async (page: Page, code: string, name: string) => {
    await page.goto('/suppliers')
    await clickLink(page.getByRole('link', { name: '新規登録' }), '**/suppliers/new')
    await field(page, '仕入先コード').fill(code)
    await field(page, '名称').fill(name)
    await field(page, '住所').fill('東京都千代田区9-9-9')
    await page.getByRole('button', { name: '登録する' }).click()
    await expect(row(page, code)).toBeVisible()
  }

  test('仕入先を登録・編集・削除できる', async ({ page }) => {
    acceptDialogs(page)
    const suffix = uniqueSuffix()
    const code = `E2ESUP${suffix}`
    await createSupplier(page, code, `E2E仕入先${suffix}`)

    // 編集: 名称を変更する
    const renamed = `E2E仕入先変更${suffix}`
    await clickLink(row(page, code).getByRole('link', { name: '編集' }), /\/suppliers\/\d+\/edit/)
    await field(page, '名称').fill(renamed)
    await page.getByRole('button', { name: '更新する' }).click()
    await expect(row(page, code)).toContainText(renamed)

    // 削除: 入庫予定から参照されていない仕入先は削除できる
    await row(page, code).getByRole('button', { name: '削除' }).click()
    await expect(row(page, code)).toHaveCount(0)
  })

  test('入庫予定CSV取り込みはバッチとして開始される', async ({ page }) => {
    const suffix = uniqueSuffix()
    const supplierCode = `E2ESUP${suffix}`
    await createSupplier(page, supplierCode, `E2E取込仕入先${suffix}`)

    const scheduleNumber = `E2E-INB-CSV-${Date.now()}`
    const csv = [
      'schedule_number,supplier_code,warehouse_code,scheduled_date,product_code,quantity',
      `${scheduleNumber},${supplierCode},E2EWH,${dateAfter(15)},E2E-001,2`,
      `${scheduleNumber},${supplierCode},E2EWH,${dateAfter(15)},E2E-MAIL,1`,
    ].join('\n')
    await page.goto('/inbound_schedules/import')
    await page.locator('input[type="file"]').setInputFiles({
      name: 'inbound_schedules.csv',
      mimeType: 'text/csv',
      buffer: Buffer.from(csv),
    })
    await page.getByRole('button', { name: '取り込む' }).click()
    // バッチ詳細画面に遷移し、種別が表示される
    await expect(page.getByText('入庫予定CSV取り込み')).toBeVisible()
    await expect(page.getByText(/対象 2 \//)).toBeVisible()
  })

  test('入庫予定を登録・編集・削除できる', async ({ page }) => {
    acceptDialogs(page)
    const suffix = uniqueSuffix()
    const supplierCode = `E2ESUP${suffix}`
    const supplierName = `E2E入庫仕入先${suffix}`
    await createSupplier(page, supplierCode, supplierName)

    const scheduleNumber = `E2E-INB-${Date.now()}`
    await page.goto('/inbound_schedules')
    await clickLink(page.getByRole('link', { name: '新規登録' }), '**/inbound_schedules/new')
    await field(page, '入庫予定番号').fill(scheduleNumber)
    await selectField(page, '仕入先').selectOption({ label: `${supplierCode} ${supplierName}` })
    await selectField(page, '倉庫').selectOption({ label: 'E2EWH E2Eメイン倉庫' })
    await selectField(page, '商品').selectOption({ label: 'E2E-001 E2E通常商品' })
    await field(page, '個数').fill('4')
    await field(page, '入庫予定日').fill(dateAfter(14))
    await page.getByRole('button', { name: '登録する' }).click()
    // 登録のPOST完了（一覧への遷移）を待ってから絞り込み直す。
    // 待たずに goto すると送信が中断され、登録が実行されないことがある
    await page.waitForURL('**/inbound_schedules')

    await gotoList(page, '/inbound_schedules', { schedule_number: scheduleNumber })
    const created = row(page, scheduleNumber)
    await expect(created).toBeVisible()
    await expect(created).toContainText(supplierName)
    await expect(created).toContainText('E2E-001 E2E通常商品')
    await expect(created.getByText('予定', { exact: true })).toBeVisible()

    // 編集: 個数を変更する
    await clickLink(created.getByRole('link', { name: '編集' }), /\/inbound_schedules\/\d+\/edit/)
    await field(page, '個数').fill('6')
    await page.getByRole('button', { name: '更新する' }).click()
    await page.waitForURL('**/inbound_schedules')
    await gotoList(page, '/inbound_schedules', { schedule_number: scheduleNumber })
    const updated = row(page, scheduleNumber)
    await expect(updated).toBeVisible()
    await expect(updated).toContainText('6')

    // 削除: 一覧から消える
    await updated.getByRole('button', { name: '削除' }).click()
    await expect(row(page, scheduleNumber)).toHaveCount(0)
  })

  test('入庫確定で在庫が増え、入庫取消で在庫が戻る', async ({ page }) => {
    acceptDialogs(page)
    const suffix = uniqueSuffix()
    const supplierCode = `E2ESUP${suffix}`
    const supplierName = `E2E確定仕入先${suffix}`
    await createSupplier(page, supplierCode, supplierName)

    // 在庫の増減を確実に追えるよう、このテスト専用の商品を作る
    const productCode = `E2E-INB-P-${Date.now()}`
    const productName = `E2E入庫テスト商品${suffix}`
    await createProduct(page, productCode, productName)

    const scheduleNumber = `E2E-INB-RCV-${Date.now()}`
    await page.goto('/inbound_schedules')
    await clickLink(page.getByRole('link', { name: '新規登録' }), '**/inbound_schedules/new')
    await field(page, '入庫予定番号').fill(scheduleNumber)
    await selectField(page, '仕入先').selectOption({ label: `${supplierCode} ${supplierName}` })
    await selectField(page, '倉庫').selectOption({ label: 'E2EWH E2Eメイン倉庫' })
    await selectField(page, '商品').selectOption({ label: `${productCode} ${productName}` })
    await field(page, '個数').fill('4')
    await field(page, '入庫予定日').fill(dateAfter(14))
    await page.getByRole('button', { name: '登録する' }).click()
    await page.waitForURL('**/inbound_schedules')
    await gotoList(page, '/inbound_schedules', { schedule_number: scheduleNumber })
    const created = row(page, scheduleNumber)
    await expect(created).toBeVisible()

    // 入庫確定: 棚001を選んで確定すると「入庫済」になる
    await clickLink(
      created.getByRole('link', { name: '入庫確定' }),
      /\/inbound_schedules\/\d+\/receiving/,
    )
    const shelfSelect = selectField(page, `入庫先の棚（${productCode} ${productName}）`)
    await shelfSelect.selectOption({ label: 'E2EL E2E第1ロケーション / 棚001' })
    await page.getByRole('button', { name: '入庫を確定する' }).click()
    // 確定のPOST完了（一覧への遷移）を待ってから絞り込み直す。
    // 待たずに goto すると送信が中断され、入庫確定が実行されない
    await page.waitForURL('**/inbound_schedules')
    await gotoList(page, '/inbound_schedules', { schedule_number: scheduleNumber })
    const received = row(page, scheduleNumber)
    await expect(received).toBeVisible()
    await expect(received.getByText('入庫済', { exact: true })).toBeVisible()

    // 在庫: 棚001に4個できている（商品コードで絞り込んだ在庫一覧で確認）
    await page.goto(`/stocks?code=${productCode}`)
    await expect(row(page, '棚001')).toContainText('4 個')

    // 入庫取消: 「予定」に戻り、在庫も0に戻る
    await gotoList(page, '/inbound_schedules', { schedule_number: scheduleNumber })
    await clickLink(
      row(page, scheduleNumber).getByRole('link', { name: '入庫取消' }),
      /\/inbound_schedules\/\d+\/receiving/,
    )
    await expect(page.getByText('E2EL E2E第1ロケーション / 棚001')).toBeVisible()
    await page.getByRole('button', { name: '入庫を取り消す' }).click()
    await page.waitForURL('**/inbound_schedules')
    await gotoList(page, '/inbound_schedules', { schedule_number: scheduleNumber })
    const cancelled = row(page, scheduleNumber)
    await expect(cancelled).toBeVisible()
    await expect(cancelled.getByText('予定', { exact: true })).toBeVisible()

    await page.goto(`/stocks?code=${productCode}`)
    await expect(row(page, '棚001')).toContainText('0 個')
  })
})
