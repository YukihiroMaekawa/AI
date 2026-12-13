import { test, expect } from '@playwright/test'
import {
  clickLink,
  createOrder,
  createProduct,
  field,
  row,
  selectField,
  dateAfter,
  uniqueSuffix,
} from './helpers'

test.describe('注文', () => {
  test('複数明細の注文を登録できる', async ({ page }) => {
    const orderNumber = `E2E-O-${Date.now()}`
    await page.goto('/orders')
    await clickLink(page.getByRole('link', { name: '新規登録' }), '**/orders/new')
    await field(page, '注文番号').fill(orderNumber)
    await selectField(page, '顧客').selectOption({ index: 1 })
    await selectField(page, '商品').selectOption({ label: 'E2E-001 E2E通常商品' })
    await field(page, '個数').fill('2')
    // 2行目を追加
    await page.getByRole('button', { name: '明細を追加' }).click()
    const selects = page.locator('select')
    await selects.nth(2).selectOption({ label: 'E2E-MAIL E2Eメール便商品' })
    const secondRow = page
      .locator('xpath=//button[@aria-label="明細を削除"]/ancestor::div[1]')
      .last()
    await secondRow.locator('input').fill('1')
    await field(page, '出荷先名').fill('E2E花子')
    await field(page, '出荷先住所').fill('大阪府大阪市1-1-1')
    await field(page, '配送予定日').fill(dateAfter(14))
    await page.getByRole('button', { name: '登録する' }).click()

    const created = row(page, orderNumber)
    await expect(created).toBeVisible()
    // 一覧は明細ごとに商品を表示する。2明細とも登録されていることを確認
    await expect(created).toContainText('E2E-001 E2E通常商品')
    await expect(created).toContainText('E2E-MAIL E2Eメール便商品')
    await expect(created.getByText('未出荷')).toBeVisible()
  })

  test('注文番号で検索できる', async ({ page }) => {
    await page.goto('/orders')
    await field(page, '注文番号').fill('E2E-ORD-002')
    await page.getByRole('button', { name: '検索' }).click()
    const target = row(page, 'E2E-ORD-002')
    await expect(target).toBeVisible()
    await expect(target.getByText('引当済')).toBeVisible()
    await expect(page.getByText('E2E-ORD-007')).toHaveCount(0)
  })

  test('CSV取り込みはバッチとして開始される', async ({ page }) => {
    const orderNumber = `E2E-CSV-${Date.now()}`
    const csv = [
      'order_number,customer_code,used_points,product_code,quantity,recipient_name,recipient_address,recipient_phone,delivery_date',
      `${orderNumber},E2E-CUS,0,E2E-001,2,CSV太郎,東京都,090-0000-0000,${dateAfter(15)}`,
      `${orderNumber},E2E-CUS,0,E2E-MAIL,1,CSV太郎,東京都,090-0000-0000,${dateAfter(15)}`,
    ].join('\n')
    await page.goto('/orders/import')
    await page.locator('input[type="file"]').setInputFiles({
      name: 'orders.csv',
      mimeType: 'text/csv',
      buffer: Buffer.from(csv),
    })
    await page.getByRole('button', { name: '取り込む' }).click()
    // バッチ詳細画面に遷移し、種別が表示される
    await expect(page.getByText('注文CSV取り込み')).toBeVisible()
    await expect(page.getByText(/対象 2 \//)).toBeVisible()
  })
  test('価格のある商品の注文は一覧に税込金額が表示される', async ({ page }) => {
    const suffix = uniqueSuffix()
    const code = `E2E-PRICE-${suffix}`
    await createProduct(page, code, 'E2E価格商品', { price: '1000', taxRate: '10%' })

    const orderNumber = `E2E-O-PRICE-${suffix}`
    await createOrder(page, orderNumber, {
      productLabel: `${code} E2E価格商品`,
      quantity: '2',
    })

    // 税抜1,000円×2個＋消費税10% = 2,200円
    await expect(row(page, orderNumber)).toContainText('2,200円')
  })
})
