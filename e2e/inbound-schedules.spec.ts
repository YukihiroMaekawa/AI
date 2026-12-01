import { test, expect, type Page } from '@playwright/test'
import { acceptDialogs, field, row, selectField } from './helpers'

// 仕入先マスターと入庫予定（登録〜編集〜削除）の E2E。
// 入庫予定は仕入先マスターを参照するため、仕入先の登録から通しで確認する。
test.describe('入庫予定', () => {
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

  test('仕入先を登録・編集・削除できる', async ({ page }) => {
    acceptDialogs(page)
    const suffix = Date.now() % 100000
    const code = `E2ESUP${suffix}`
    await createSupplier(page, code, `E2E仕入先${suffix}`)

    // 編集: 名称を変更する
    const renamed = `E2E仕入先変更${suffix}`
    await row(page, code).getByRole('link', { name: '編集' }).click()
    await field(page, '名称').fill(renamed)
    // 遷移直後の最初の入力はフォームの状態に反映されないことがあるため入れ直す
    await field(page, '名称').fill(renamed)
    await page.getByRole('button', { name: '更新する' }).click()
    await expect(row(page, code)).toContainText(renamed)

    // 削除: 入庫予定から参照されていない仕入先は削除できる
    await row(page, code).getByRole('button', { name: '削除' }).click()
    await expect(row(page, code)).toHaveCount(0)
  })

  test('入庫予定CSV取り込みはバッチとして開始される', async ({ page }) => {
    const suffix = Date.now() % 100000
    const supplierCode = `E2ESUP${suffix}`
    await createSupplier(page, supplierCode, `E2E取込仕入先${suffix}`)

    const scheduleNumber = `E2E-INB-CSV-${Date.now()}`
    const csv = [
      'schedule_number,supplier_code,warehouse_code,scheduled_date,product_code,quantity',
      `${scheduleNumber},${supplierCode},E2EWH,2026-12-27,E2E-001,2`,
      `${scheduleNumber},${supplierCode},E2EWH,2026-12-27,E2E-MAIL,1`,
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
    const suffix = Date.now() % 100000
    const supplierCode = `E2ESUP${suffix}`
    const supplierName = `E2E入庫仕入先${suffix}`
    await createSupplier(page, supplierCode, supplierName)

    const scheduleNumber = `E2E-INB-${Date.now()}`
    await page.goto('/inbound_schedules')
    await page.getByRole('link', { name: '新規登録' }).click()
    await field(page, '入庫予定番号').fill(scheduleNumber)
    await selectField(page, '仕入先').selectOption({ label: `${supplierCode} ${supplierName}` })
    await selectField(page, '倉庫').selectOption({ label: 'E2EWH E2Eメイン倉庫' })
    await selectField(page, '商品').selectOption({ label: 'E2E-001 E2E通常商品' })
    await field(page, '個数').fill('4')
    await field(page, '入庫予定日').fill('2026-12-26')
    // 遷移直後の最初の入力はフォームの状態に反映されないことがあるため入れ直す
    await field(page, '入庫予定番号').fill(scheduleNumber)
    await page.getByRole('button', { name: '登録する' }).click()

    const created = row(page, scheduleNumber)
    await expect(created).toBeVisible()
    await expect(created).toContainText(supplierName)
    await expect(created).toContainText('E2E-001 E2E通常商品')
    await expect(created.getByText('予定', { exact: true })).toBeVisible()

    // 編集: 個数を変更する
    await created.getByRole('link', { name: '編集' }).click()
    await field(page, '個数').fill('6')
    // 遷移直後の最初の入力はフォームの状態に反映されないことがあるため入れ直す
    await field(page, '個数').fill('6')
    await page.getByRole('button', { name: '更新する' }).click()
    const updated = row(page, scheduleNumber)
    await expect(updated).toBeVisible()
    await expect(updated).toContainText('6')

    // 削除: 一覧から消える
    await updated.getByRole('button', { name: '削除' }).click()
    await expect(row(page, scheduleNumber)).toHaveCount(0)
  })
})
