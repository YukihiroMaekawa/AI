import { test, expect } from './fixtures'
import {
  acceptDialogs,
  clickLink,
  field,
  gotoList,
  row,
  selectField,
  uniqueSuffix,
  dateAfter,
} from './helpers'

// 顧客マスターと注文への紐付けの E2E（登録〜詳細〜編集、注文登録で顧客を選択）
test.describe('顧客管理', () => {
  test('顧客を登録・編集し、注文に紐付けられる', async ({ page }) => {
    const suffix = uniqueSuffix()
    const code = `E2ECUS-${suffix}`
    const name = `E2E顧客${suffix}`

    await page.goto('/customers')
    await clickLink(page.getByRole('link', { name: '新規登録' }), '**/customers/new')
    await field(page, '顧客コード').fill(code)
    await field(page, '名称').fill(name)
    await field(page, '住所').fill('東京都千代田区2-2-2')
    await field(page, '電話').fill('090-0000-1234')
    await field(page, 'メール').fill('e2e@example.com')
    await page.getByRole('button', { name: '登録する' }).click()
    await page.waitForURL('**/customers')

    await gotoList(page, '/customers', { code })
    const created = row(page, code)
    await expect(created).toBeVisible()
    await expect(created).toContainText('0pt')
    await expect(created).toContainText('ランク1（還元率1%）')

    // 詳細でポイント残高と履歴（まだ無いこと）を確認する
    await clickLink(created.getByRole('link', { name: '詳細' }), /\/customers\/\d+$/)
    await expect(page.getByText('ポイント残高: 0pt')).toBeVisible()
    await expect(page.getByText('ランク: ランク1（ポイント還元率1%）')).toBeVisible()
    await expect(page.getByText('累計購入金額: 0円')).toBeVisible()
    await expect(page.getByText('ポイント履歴はまだありません')).toBeVisible()
    await expect(page.getByText('有効なポイントはありません')).toBeVisible()

    // ポイントを手動で増やし、履歴に理由付きで残ることを確認する
    acceptDialogs(page, /ポイントを\d+pt(増やし|減らし)ます/)
    await field(page, 'ポイント数').fill('100')
    await field(page, '理由').fill('キャンペーン特典')
    await page.getByRole('button', { name: '調整する' }).click()
    await expect(page.getByText('ポイント残高: 100pt')).toBeVisible()
    // 有効期限ロットとポイント履歴の両方に「手動追加」行が出るため、
    // 履歴側（後ろの行）で確認する
    await expect(row(page, '手動追加').last()).toContainText('+100pt')
    await expect(row(page, '手動追加').last()).toContainText('キャンペーン特典')
    await expect(page.getByText('ポイント有効期限')).toBeVisible()
    await expect(row(page, '手動追加').first()).toContainText('100pt')

    // ポイントを手動で減らす
    await page.getByText('減らす', { exact: true }).click()
    await field(page, 'ポイント数').fill('30')
    await field(page, '理由').fill('誤付与の取消')
    await page.getByRole('button', { name: '調整する' }).click()
    await expect(page.getByText('ポイント残高: 70pt')).toBeVisible()
    await expect(row(page, '手動削減')).toContainText('-30pt')
    await expect(row(page, '手動削減')).toContainText('誤付与の取消')

    // 編集で名称を変更する
    await clickLink(page.getByRole('link', { name: '編集' }), /\/customers\/\d+\/edit/)
    const renamed = `${name}改`
    await field(page, '名称').fill(renamed)
    await page.getByRole('button', { name: '更新する' }).click()
    await page.waitForURL('**/customers')
    await gotoList(page, '/customers', { code })
    await expect(row(page, code)).toContainText(renamed)

    // 注文登録でこの顧客を選択し、一覧に顧客が表示される
    const orderNumber = `E2E-CUS-ORD-${suffix}`
    await page.goto('/orders')
    await clickLink(page.getByRole('link', { name: '新規登録' }), '**/orders/new')
    await field(page, '注文番号').fill(orderNumber)
    await selectField(page, '顧客').selectOption({
      label: `${code} ${renamed}（ポイント残高 70pt）`,
    })
    await selectField(page, '販売用商品CD').selectOption({ label: 'E2E-001 E2E通常商品' })
    await field(page, '個数').fill('1')
    await field(page, '出荷先名').fill('E2E花子')
    await field(page, '出荷先住所').fill('大阪府大阪市1-1-1')
    await field(page, '配送予定日').fill(dateAfter(14))
    await selectField(page, '支払い方法').selectOption({ label: 'クレジットカード' })
    await page.getByRole('button', { name: '登録する' }).click()
    await page.waitForURL('**/orders')

    await gotoList(page, '/orders', { order_number: orderNumber })
    await expect(row(page, orderNumber)).toContainText(`${code} ${renamed}`)

    // その注文に紐付く問い合わせを登録する
    const subject = `配送状況の確認${suffix}`
    await page.goto('/inquiries/new')
    await field(page, '件名').fill(subject)
    await field(page, '問い合わせ元氏名').fill(renamed)
    await selectField(page, '分類').selectOption({ label: '配送について' })
    await field(page, '関連注文番号').fill(orderNumber)
    await field(page, '問い合わせ内容').fill('いつ届きますか')
    await page.getByRole('button', { name: '登録する' }).click()
    await expect(page.getByRole('heading', { name: subject })).toBeVisible()

    // 顧客詳細に注文履歴と問い合わせ履歴（チャット形式）が出る
    await gotoList(page, '/customers', { code })
    await clickLink(row(page, code).getByRole('link', { name: '詳細' }), /\/customers\/\d+$/)
    await expect(page.getByText('注文履歴')).toBeVisible()
    await expect(page.getByRole('link', { name: orderNumber })).toBeVisible()
    await expect(page.getByText('問い合わせ履歴')).toBeVisible()
    await expect(page.getByRole('link', { name: subject })).toBeVisible()
    await expect(page.getByText('いつ届きますか')).toBeVisible()
  })
})
