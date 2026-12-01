import { test, expect, type Page } from '@playwright/test'
import { field, row, seed, selectField } from './helpers'

// 統計カードの数値（値の直後に単位が並ぶレイアウトなので、単位の直前の要素を引く）
const cardValue = (page: Page, suffix: string) =>
  page.locator(`xpath=//*[normalize-space(text())="${suffix}"]/preceding-sibling::*[1]`)

test.describe('ダッシュボード', () => {
  test('統計カードと直近の注文が表示される', async ({ page }) => {
    await page.goto('/')
    await expect(page.getByText('今月の注文件数')).toBeVisible()
    await expect(page.getByText('直近の注文')).toBeVisible()
    await expect(page.getByText(seed.orders.packed)).toBeVisible()
    await expect(page.getByText(seed.orders.pending)).toBeVisible()
  })

  // この spec は allocations / batches の後に実行されるが、それらは
  // 注文・商品・在庫の件数を変えないため、集計はシードの状態と一致する
  test('統計カードの数値とステータス内訳がシードデータと一致する', async ({ page }) => {
    await page.goto('/')
    // 統計カード: 商品4品目 / 在庫総数102個 / 今月の注文6件
    await expect(cardValue(page, '品目')).toHaveText('4')
    await expect(cardValue(page, '個')).toHaveText('102')
    await expect(cardValue(page, '件').first()).toHaveText('6')
    // 先月の注文は無いため比較ではなくその旨が表示される
    await expect(page.getByText('先月のデータがありません')).toBeVisible()
    // 出庫待ちカードの注記には未出荷の件数が入る
    await expect(page.getByText('未出荷は 3 件')).toBeVisible()

    // ステータス内訳: 未出荷3 / 引当済1 / 箱割り済2 / 出荷済0 / キャンセル0
    await expect(page.getByText('全 6 件')).toBeVisible()
    await expect(page.getByText('未出荷 3', { exact: true })).toBeVisible()
    await expect(page.getByText('引当済 1', { exact: true })).toBeVisible()
    await expect(page.getByText('箱割り済 2', { exact: true })).toBeVisible()
    await expect(page.getByText('出荷済 0', { exact: true })).toBeVisible()
    await expect(page.getByText('キャンセル 0', { exact: true })).toBeVisible()
  })

  // 在庫アラート: 下限数を設定した専用商品を作り、在庫が下限未満の状態で
  // ダッシュボードと在庫一覧にアラートが出ることを確認する（上の2テストの後に置き、
  // 統計カードの件数アサーションへ影響させない）
  test('在庫下限数を下回る商品がダッシュボードと在庫一覧にアラート表示される', async ({ page }) => {
    const suffix = Date.now() % 100000
    const productCode = `E2E-LS-P-${Date.now()}`
    const productName = `E2Eアラートテスト商品${suffix}`

    // 専用商品を作る（在庫下限数5）
    await page.goto('/products')
    await page.getByRole('link', { name: '新規登録' }).click()
    await field(page, '商品コード').fill(productCode)
    await field(page, '商品名').fill(productName)
    await field(page, 'カテゴリ').fill('食品')
    await field(page, '重量（g）').fill('300')
    await field(page, '在庫下限数').fill('5')
    // 遷移直後の最初の入力はフォームの状態に反映されないことがあるため入れ直す
    await field(page, '商品コード').fill(productCode)
    await page.getByRole('button', { name: '登録する' }).click()
    await expect(row(page, productCode)).toBeVisible()

    // 在庫を2個だけ登録する（引当可能2 < 下限5 でアラート対象になる）
    await page.goto('/stocks')
    await page.getByRole('link', { name: '在庫登録' }).click()
    await selectField(page, '商品').selectOption({ label: `${productCode} ${productName}` })
    await page
      .getByLabel('棚', { exact: true })
      .selectOption({ label: 'E2EL E2E第1ロケーション / 棚001' })
    await field(page, '数量').fill('2')
    // 遷移直後の最初の入力はフォームの状態に反映されないことがあるため入れ直す
    await field(page, '数量').fill('2')
    await page.getByRole('button', { name: '登録する' }).click()
    await expect(page.getByText(productName)).toBeVisible()

    // ダッシュボードにアラート件数と対象商品が出る
    await page.goto('/')
    await expect(page.getByText('在庫アラート', { exact: true })).toBeVisible()
    await expect(page.getByText('1 件', { exact: true })).toBeVisible()
    const alertRow = row(page, productName)
    await expect(alertRow).toBeVisible()
    await expect(alertRow).toContainText('2')
    await expect(alertRow).toContainText('5')

    // 在庫一覧でも対象商品のグループに警告バッジが出る
    await page.goto(`/stocks?code=${productCode}`)
    await expect(page.getByText('在庫アラート（引当可能 2 / 下限 5）')).toBeVisible()
  })

  // 遅延アラート: 配送予定日が過去の未出荷注文を作り、ダッシュボードの
  // 遅延アラート（注文）と注文一覧の遅延バッジを確認する（統計カードの
  // 件数アサーションへ影響させないよう、最後に置く）
  test('配送予定日を過ぎた未出荷注文がダッシュボードと注文一覧に遅延表示される', async ({
    page,
  }) => {
    const orderNumber = `E2E-OD-${Date.now()}`
    await page.goto('/orders')
    await page.getByRole('link', { name: '新規登録' }).click()
    await field(page, '注文番号').fill(orderNumber)
    await selectField(page, '商品').selectOption({ label: 'E2E-001 E2E通常商品' })
    await field(page, '個数').fill('1')
    await field(page, '出荷先名').fill('E2E遅延テスト')
    await field(page, '出荷先住所').fill('東京都千代田区1-1-1')
    await field(page, '配送予定日').fill('2020-01-06')
    // 遷移直後の最初の入力はフォームの状態に反映されないことがあるため入れ直す
    await field(page, '注文番号').fill(orderNumber)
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
})
