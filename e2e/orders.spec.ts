import { test, expect } from './fixtures'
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
    await selectField(page, '販売用商品CD').selectOption({ label: 'E2E-001 E2E通常商品' })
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
    await selectField(page, '支払い方法').selectOption({ label: 'クレジットカード' })
    await page.getByRole('button', { name: '登録する' }).click()

    const created = row(page, orderNumber)
    await expect(created).toBeVisible()
    // 一覧は明細ごとに商品を表示する。2明細とも登録されていることを確認
    await expect(created).toContainText('E2E-001 E2E通常商品')
    await expect(created).toContainText('E2E-MAIL E2Eメール便商品')
    await expect(created.getByText('未出荷')).toBeVisible()
    // クレジットカード注文はカード未登録で表示される
    // （E2E環境は Stripe キー未設定のため登録画面へは進まない）
    await expect(created.getByText('カード未登録')).toBeVisible()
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
      'order_number,customer_code,used_points,sales_code,quantity,recipient_name,recipient_address,recipient_phone,delivery_date,payment_method',
      `${orderNumber},E2E-CUS,0,E2E-001,2,CSV太郎,東京都,090-0000-0000,${dateAfter(15)},credit_card`,
      `${orderNumber},E2E-CUS,0,E2E-MAIL,1,CSV太郎,東京都,090-0000-0000,${dateAfter(15)},credit_card`,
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
    // クレジットカード注文はカード未登録で、カード登録ボタンが出る。
    // E2E環境は Stripe キー未設定のため無効で、案内も表示される
    await expect(row(page, orderNumber).getByText('カード未登録')).toBeVisible()
    await expect(row(page, orderNumber).getByRole('button', { name: 'カード登録' })).toBeDisabled()
    await expect(page.getByText(/カード登録・決済は未設定のため利用できません/)).toBeVisible()
  })

  test('ポイント残高・上限・付与見込みを表示し、未出荷中は使用ポイントを変更できる', async ({
    page,
  }) => {
    const orderNumber = `E2E-O-POINT-${uniqueSuffix()}`
    await page.goto('/orders')
    await clickLink(page.getByRole('link', { name: '新規登録' }), '**/orders/new')
    await field(page, '注文番号').fill(orderNumber)
    await selectField(page, '顧客').selectOption({
      label: 'E2E-CUS E2E顧客（ポイント残高 100pt）',
    })
    await selectField(page, '販売用商品CD').selectOption({ label: 'E2E-PRICED E2E価格あり商品' })

    // 残高100pt・注文金額1,100円のため上限は100pt、付与見込みは1,100円×1%
    await expect(page.getByText('ポイント残高', { exact: true })).toBeVisible()
    await expect(page.getByText('100pt', { exact: true }).first()).toBeVisible()
    await expect(page.getByText('利用可能上限')).toBeVisible()
    await expect(page.getByText('11pt')).toBeVisible()

    await page.getByRole('button', { name: '全額利用' }).click()
    await expect(field(page, '使用ポイント')).toHaveValue('100')
    // ポイント割引後1,000円×1%で付与見込みが更新される
    await expect(page.getByText('10pt')).toBeVisible()

    await field(page, '出荷先名').fill('E2Eポイント太郎')
    await field(page, '出荷先住所').fill('東京都千代田区1-1-1')
    await field(page, '配送予定日').fill(dateAfter(14))
    await selectField(page, '支払い方法').selectOption({ label: 'クレジットカード' })
    await page.getByRole('button', { name: '登録する' }).click()
    await expect(row(page, orderNumber)).toContainText('1,000円')

    // 未出荷の間は使用ポイントを変更でき、差分が金額に反映される
    await clickLink(
      row(page, orderNumber).getByRole('link', { name: '編集' }),
      /\/orders\/\d+\/edit/,
    )
    await expect(page.getByText(/現在の使用分 100pt/)).toBeVisible()
    await field(page, '使用ポイント').fill('40')
    await page.getByRole('button', { name: '更新する' }).click()
    await expect(row(page, orderNumber)).toContainText('1,060円')

    // シード顧客の残高を戻すため、使用ポイントを0に戻す
    await clickLink(
      row(page, orderNumber).getByRole('link', { name: '編集' }),
      /\/orders\/\d+\/edit/,
    )
    await field(page, '使用ポイント').fill('0')
    await page.getByRole('button', { name: '更新する' }).click()
    await expect(row(page, orderNumber)).toContainText('1,100円')
  })
})
