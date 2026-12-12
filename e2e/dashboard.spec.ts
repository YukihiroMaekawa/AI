import { test, expect, type Page } from '@playwright/test'
import { clickLink, field, row, selectField } from './helpers'

// 統計カードの数値（値の直後に単位が並ぶレイアウトなので、単位の直前の要素を引く）
const cardValue = (page: Page, suffix: string) =>
  page.locator(`xpath=//*[normalize-space(text())="${suffix}"]/preceding-sibling::*[1]`)

test.describe('ダッシュボード', () => {
  test('統計カードと直近の注文が表示される', async ({ page }) => {
    await page.goto('/')
    await expect(page.getByText('今月の注文件数')).toBeVisible()
    await expect(page.getByText('直近の注文')).toBeVisible()
    // 直近の注文（新しい順）に注文が並ぶ。どの注文が載るかは他specの
    // 作成状況で変わるため、特定の注文番号では検証しない
    await expect(page.locator('main table tbody tr').first()).toBeVisible()
  })

  // 集計値そのものの正しさは RSpec（spec/services/dashboard_stats_spec.rb）が
  // フィクスチャの具体値で担保する。E2Eは共有DBの状態（他specが作った
  // 注文・商品・在庫）に依存しないよう、数値が表示されることだけを見る
  test('統計カードの数値とステータス内訳が表示される', async ({ page }) => {
    await page.goto('/')
    // 統計カード: 商品数 / 在庫総数 / 今月の注文件数が数値で出る
    await expect(cardValue(page, '品目')).toHaveText(/^\d+$/)
    await expect(cardValue(page, '個')).toHaveText(/^\d+$/)
    await expect(cardValue(page, '件').first()).toHaveText(/^\d+$/)
    // 前月比の注記（先月データの有無で文言が変わる）
    await expect(page.getByText(/先月のデータがありません|先月との比較/)).toBeVisible()
    // 出庫待ちカードの注記には未出荷の件数が入る
    await expect(page.getByText(/未出荷は \d+ 件/)).toBeVisible()

    // ステータス内訳: 総件数と各ステータスの件数が表示される
    await expect(page.getByText(/^全 \d+ 件$/)).toBeVisible()
    for (const label of ['未出荷', '引当済', '箱割り済', '出荷済', 'キャンセル']) {
      await expect(page.getByText(new RegExp(`^${label} \\d+$`))).toBeVisible()
    }
  })

  // 在庫アラート: 下限数を設定した専用商品を作り、在庫が下限未満の状態で
  // ダッシュボードと在庫一覧にアラートが出ることを確認する
  test('在庫下限数を下回る商品がダッシュボードと在庫一覧にアラート表示される', async ({ page }) => {
    const suffix = Date.now() % 100000
    const productCode = `E2E-LS-P-${Date.now()}`
    const productName = `E2Eアラートテスト商品${suffix}`

    // 専用商品を作る（在庫下限数5）
    await page.goto('/products')
    await clickLink(page.getByRole('link', { name: '新規登録' }), '**/products/new')
    await field(page, '商品コード').fill(productCode)
    await field(page, '商品名').fill(productName)
    await field(page, 'カテゴリ').fill('食品')
    await field(page, '重量（g）').fill('300')
    await field(page, '在庫下限数').fill('5')
    await page.getByRole('button', { name: '登録する' }).click()
    await expect(row(page, productCode)).toBeVisible()

    // 在庫を2個だけ登録する（未引当2 < 下限5 でアラート対象になる）
    await page.goto('/stocks')
    await clickLink(page.getByRole('link', { name: '在庫登録' }), '**/stocks/new')
    await selectField(page, '商品').selectOption({ label: `${productCode} ${productName}` })
    await page
      .getByLabel('棚', { exact: true })
      .selectOption({ label: 'E2EL E2E第1ロケーション / 棚001' })
    await field(page, '数量').fill('2')
    await page.getByRole('button', { name: '登録する' }).click()
    await expect(page.getByText(productName)).toBeVisible()

    // ダッシュボードにアラート件数と対象商品が出る
    await page.goto('/')
    await expect(page.getByText('在庫アラート', { exact: true })).toBeVisible()
    // アラート総数は他specの作成状況で変わりうるため件数そのものは固定しない
    await expect(page.getByText(/^\d+ 件$/).first()).toBeVisible()
    const alertRow = row(page, productName)
    await expect(alertRow).toBeVisible()
    await expect(alertRow).toContainText('2')
    await expect(alertRow).toContainText('5')

    // 在庫一覧でも対象商品のグループに警告バッジが出る
    await page.goto(`/stocks?code=${productCode}`)
    await expect(page.getByText('在庫アラート（未引当 2 / 下限 5）')).toBeVisible()
  })

  // 遅延アラート: 配送予定日が過去の未出荷注文を作り、ダッシュボードの
  // 遅延アラート（注文）と注文一覧の遅延バッジを確認する
  test('配送予定日を過ぎた未出荷注文がダッシュボードと注文一覧に遅延表示される', async ({
    page,
  }) => {
    const orderNumber = `E2E-OD-${Date.now()}`
    await page.goto('/orders')
    await clickLink(page.getByRole('link', { name: '新規登録' }), '**/orders/new')
    await field(page, '注文番号').fill(orderNumber)
    await selectField(page, '商品').selectOption({ label: 'E2E-001 E2E通常商品' })
    await field(page, '個数').fill('1')
    await field(page, '出荷先名').fill('E2E遅延テスト')
    await field(page, '出荷先住所').fill('東京都千代田区1-1-1')
    await field(page, '配送予定日').fill('2020-01-06')
    await page.getByRole('button', { name: '登録する' }).click()

    // 注文一覧で遅延バッジが出る
    const created = row(page, orderNumber)
    await expect(created).toBeVisible()
    await expect(created).toContainText(/遅延 \d+ 日/)

    // ダッシュボードの遅延アラート（注文）に載る（直近の注文にも同じ注文番号が
    // 出るため、カード内にスコープして確認する）
    await page.goto('/')
    const overdueCard = page.locator('.mantine-Card-root', { hasText: '遅延アラート（注文）' })
    await expect(overdueCard.getByText(orderNumber)).toBeVisible()
    await expect(overdueCard).toContainText('2020-01-06')
    await expect(overdueCard).toContainText(/遅延日数/)
  })

  // 期限接近アラート: 賞味期限が3日後の在庫を登録し、ダッシュボードの
  // 期限接近アラートに商品・賞味期限・残り日数が出ることを確認する
  test('賞味期限が近い在庫がダッシュボードに期限接近アラート表示される', async ({ page }) => {
    const suffix = Date.now() % 100000
    const productCode = `E2E-EX-P-${Date.now()}`
    const productName = `E2E期限テスト商品${suffix}`
    const expiry = new Date()
    expiry.setDate(expiry.getDate() + 3)
    const expiryDate = [
      expiry.getFullYear(),
      String(expiry.getMonth() + 1).padStart(2, '0'),
      String(expiry.getDate()).padStart(2, '0'),
    ].join('-')

    // 専用商品を作る
    await page.goto('/products')
    await clickLink(page.getByRole('link', { name: '新規登録' }), '**/products/new')
    await field(page, '商品コード').fill(productCode)
    await field(page, '商品名').fill(productName)
    await field(page, 'カテゴリ').fill('食品')
    await field(page, '重量（g）').fill('300')
    await page.getByRole('button', { name: '登録する' }).click()
    await expect(row(page, productCode)).toBeVisible()

    // 賞味期限3日後の在庫を登録する
    await page.goto('/stocks')
    await clickLink(page.getByRole('link', { name: '在庫登録' }), '**/stocks/new')
    await selectField(page, '商品').selectOption({ label: `${productCode} ${productName}` })
    await page
      .getByLabel('棚', { exact: true })
      .selectOption({ label: 'E2EL E2E第1ロケーション / 棚001' })
    await field(page, '数量').fill('4')
    await field(page, '賞味期限（任意）').fill(expiryDate)
    await page.getByRole('button', { name: '登録する' }).click()
    await expect(page.getByText(productName)).toBeVisible()

    // ダッシュボードの期限接近アラートに載る
    await page.goto('/')
    const expiryCard = page.locator('.mantine-Card-root', { hasText: '期限接近アラート' })
    await expect(expiryCard.getByText(productName)).toBeVisible()
    await expect(expiryCard).toContainText(expiryDate)
    await expect(expiryCard).toContainText('あと 3 日')
  })
})
