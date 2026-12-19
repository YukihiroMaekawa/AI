import { test, expect, type Page } from './fixtures'
import { acceptDialogs, clickLink, field, row, createProduct, uniqueSuffix } from './helpers'

// Webhook 管理の編集・削除・シークレット再発行・送信履歴の E2E。
// 一覧表示と新規登録そのものは webhooks.spec.ts が担当し、ここでは
// 登録後にしかできない操作と、イベント発生で生まれる送信履歴を検証する。
test.describe('Webhook管理（編集・削除・履歴）', () => {
  // 商品作成イベントを購読する Webhook を登録し、詳細画面まで進める
  const createWebhook = async (page: Page, name: string) => {
    await page.goto('/webhooks')
    await clickLink(page.getByRole('link', { name: '新規登録' }), '**/webhooks/new')
    await field(page, '名前').fill(name)
    await field(page, 'URL').fill('https://example.com/e2e-admin-hook')
    await page.getByLabel(/商品を作成/).check()
    await page.getByRole('button', { name: '登録する' }).click()
    await expect(page.getByRole('heading', { name: 'Webhook詳細' })).toBeVisible()
  }

  test('Webhookを編集すると詳細と一覧に反映される', async ({ page }) => {
    const suffix = uniqueSuffix()
    await createWebhook(page, `E2E編集前${suffix}`)

    await page.getByRole('link', { name: '編集' }).click()
    await expect(page.getByRole('heading', { name: 'Webhook編集' })).toBeVisible()
    const renamed = `E2E編集後${suffix}`
    await field(page, '名前').fill(renamed)
    await field(page, 'URL').fill('https://example.com/e2e-edited')
    await page.getByLabel(/注文を登録/).check()
    // 有効スイッチを OFF にする（ラベル文言のクリックで切り替える）
    await page.getByText('有効', { exact: true }).click({ force: true })
    await expect(page.getByRole('switch', { name: '有効' })).not.toBeChecked()
    await page.getByRole('button', { name: '更新する' }).click()

    // 詳細に編集内容が反映される（無効化・イベント追加を含む）
    await expect(page.getByRole('heading', { name: 'Webhook詳細' })).toBeVisible()
    await expect(page.getByText(renamed)).toBeVisible()
    await expect(page.getByText('https://example.com/e2e-edited')).toBeVisible()
    await expect(page.getByText('無効', { exact: true })).toBeVisible()
    await expect(page.getByText('注文を登録（order.created）')).toBeVisible()
    await expect(page.getByText('商品を作成（product.created）')).toBeVisible()

    await page.goto('/webhooks')
    const target = row(page, renamed)
    await expect(target).toContainText('https://example.com/e2e-edited')
    await expect(target).toContainText('無効')
  })

  test('Webhookを削除すると一覧から消える', async ({ page }) => {
    acceptDialogs(page)
    const name = `E2E削除${uniqueSuffix()}`
    await createWebhook(page, name)

    await page.getByRole('button', { name: '削除' }).click()
    // 確認ダイアログ承認後は一覧へ戻り、その Webhook は表示されない
    await expect(page.getByRole('heading', { name: 'Webhook管理' })).toBeVisible()
    await expect(row(page, name)).toHaveCount(0)
  })

  test('シークレットを再発行すると値が変わる', async ({ page }) => {
    acceptDialogs(page)
    const name = `E2E再発行${uniqueSuffix()}`
    await createWebhook(page, name)

    const secret = page.locator('code').first()
    const before = (await secret.textContent())!.trim()
    expect(before.length).toBeGreaterThan(10)

    await page.getByRole('button', { name: 'シークレットを再発行' }).click()
    await expect(secret).not.toHaveText(before)
    const after = (await secret.textContent())!.trim()
    expect(after.length).toBeGreaterThan(10)
    expect(after).not.toBe(before)
  })

  test('購読イベントが発生すると送信履歴に表示される', async ({ page }) => {
    const name = `E2E履歴${uniqueSuffix()}`
    await createWebhook(page, name)

    // 商品を作成して product.created を発火させる
    const code = `E2E-WH-${uniqueSuffix()}`
    await createProduct(page, code, 'E2E履歴テスト商品', { weight: '100' })

    // Webhook 詳細の送信履歴に、作成した商品宛ての配送が残る。
    // 送信状態・試行回数はワーカーの稼働状況で変わるため固定しない
    await page.goto('/webhooks')
    await row(page, name).getByRole('link', { name: '詳細' }).click()
    await expect(page.getByRole('heading', { name: 'Webhook詳細' })).toBeVisible()
    await expect(page.getByText('送信履歴はまだありません')).toHaveCount(0)
    const delivery = row(page, `商品 ${code}`)
    await expect(delivery).toBeVisible()
    await expect(delivery).toContainText('商品を作成')
    await expect(delivery).toContainText('product.created')
    await expect(delivery).toContainText(/送信待ち|成功|失敗/)
    await expect(delivery).toContainText(/\d+回/)
    await expect(page.getByText(/^送信待ち: \d+件$/)).toBeVisible()

    await page.addStyleTag({ content: 'code { filter: blur(4px); }' })
    await page.screenshot({ path: 'docs/manual/images/30-webhook-detail.png', fullPage: true })
  })

  test('入庫予定・仕入先のイベントも購読対象に選べる', async ({ page }) => {
    const name = `E2E入庫イベント${uniqueSuffix()}`
    await page.goto('/webhooks')
    await clickLink(page.getByRole('link', { name: '新規登録' }), '**/webhooks/new')
    await field(page, '名前').fill(name)
    await field(page, 'URL').fill('https://example.com/e2e-inbound-hook')
    await page.getByLabel(/仕入先を作成/).check()
    await page.getByLabel(/入庫予定を登録/).check()
    await page.getByLabel(/入庫確定/).check()
    await page.getByLabel(/入庫取消/).check()
    await page.getByRole('button', { name: '登録する' }).click()

    await expect(page.getByRole('heading', { name: 'Webhook詳細' })).toBeVisible()
    await expect(page.getByText('仕入先を作成（supplier.created）')).toBeVisible()
    await expect(page.getByText('入庫予定を登録（inbound_schedule.created）')).toBeVisible()
    await expect(page.getByText('入庫確定（inbound_schedule.received）')).toBeVisible()
    await expect(page.getByText('入庫取消（inbound_schedule.receiving_cancelled）')).toBeVisible()
  })

  test('返品・売上計上・ポイント失効のイベントも購読対象に選べる', async ({ page }) => {
    const name = `E2E返品イベント${uniqueSuffix()}`
    await page.goto('/webhooks')
    await clickLink(page.getByRole('link', { name: '新規登録' }), '**/webhooks/new')
    await field(page, '名前').fill(name)
    await field(page, 'URL').fill('https://example.com/e2e-return-hook')
    await page.getByLabel(/返品登録/).check()
    await page.getByLabel(/返品取消/).check()
    await page.getByLabel(/返品の在庫戻し/).check()
    await page.getByLabel(/売上計上/).check()
    await page.getByLabel(/ポイント失効/).check()
    await page.getByRole('button', { name: '登録する' }).click()

    await expect(page.getByRole('heading', { name: 'Webhook詳細' })).toBeVisible()
    await expect(page.getByText('返品登録（return.created）')).toBeVisible()
    await expect(page.getByText('返品取消（return.cancelled）')).toBeVisible()
    await expect(page.getByText('返品の在庫戻し（return.restocked）')).toBeVisible()
    await expect(page.getByText('売上計上（sale.recorded）')).toBeVisible()
    await expect(page.getByText('ポイント失効（point.expired）')).toBeVisible()
  })
})
