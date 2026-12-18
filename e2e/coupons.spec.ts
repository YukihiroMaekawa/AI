import { test, expect } from './fixtures'
import { clickLink, dateAfter, field, gotoList, row, selectField, uniqueSuffix } from './helpers'

// クーポンの E2E（発行〜一覧表示、注文登録でクーポン商品を指定して割引が付く）
test.describe('クーポン', () => {
  test('クーポンを発行すると一覧に表示される', async ({ page }) => {
    const suffix = uniqueSuffix()
    const code = `E2ECPN-${suffix}`

    await page.goto('/coupons')
    await expect(row(page, 'E2E-CPN-500')).toContainText('500円引き')
    await expect(row(page, 'E2E-CPN-500')).toContainText('利用可能')

    await clickLink(page.getByRole('link', { name: 'クーポンを発行' }), '**/coupons/new')
    await field(page, 'クーポン番号').fill(code)
    await field(page, '名称').fill('E2E発行テスト')
    await selectField(page, '割引種別').selectOption({ label: '定率' })
    await field(page, '割引値（定額は円、定率は%）').fill('10')
    await page.getByText('全顧客対象', { exact: true }).click()
    await page.getByRole('button', { name: '発行する' }).click()
    await page.waitForURL('**/coupons')

    await gotoList(page, '/coupons', { code })
    await expect(row(page, code)).toContainText('10%引き')
    await expect(row(page, code)).toContainText('全顧客')
    await expect(row(page, code)).toContainText('無期限')
  })

  test('注文登録でクーポン商品を指定すると割引が確定する', async ({ page }) => {
    const suffix = uniqueSuffix()
    const orderNumber = `E2E-CPN-ORD-${suffix}`

    await page.goto('/orders')
    await clickLink(page.getByRole('link', { name: '新規登録' }), '**/orders/new')
    await field(page, '注文番号').fill(orderNumber)
    await selectField(page, '顧客').selectOption({
      label: 'E2E-CUS E2E顧客（ポイント残高 100pt）',
    })
    await selectField(page, '販売用商品CD').selectOption({ label: 'E2E-PRICED E2E価格あり商品' })
    await field(page, '個数').fill('2')
    await page.getByRole('button', { name: '明細を追加' }).click()
    await page.locator('select').nth(2).selectOption({ label: 'E2E-COUPON E2Eクーポン商品' })
    await field(page, '出荷先名').fill('E2E太郎')
    await field(page, '出荷先住所').fill('東京都千代田区1-1-1')
    await field(page, '配送予定日').fill(dateAfter(14))
    await selectField(page, '支払い方法').selectOption({ label: 'クレジットカード' })
    await page.getByRole('button', { name: '登録する' }).click()
    await page.waitForURL('**/orders')

    // 一覧の合計金額は割引後（小計2,000 + 税200 - 割引500 = 1,700円）
    await gotoList(page, '/orders', { order_number: orderNumber })
    await expect(row(page, orderNumber)).toContainText('1,700円')

    // 編集画面の金額内訳にクーポン番号と割引が表示される
    await clickLink(
      row(page, orderNumber).getByRole('link', { name: '編集' }),
      /\/orders\/\d+\/edit/,
    )
    await expect(page.getByText('E2E-CPN-500（−500円）')).toBeVisible()
    await expect(page.getByText('クーポン割引', { exact: true })).toBeVisible()
  })
})
