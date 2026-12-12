import { test, expect } from '@playwright/test'
import { clickLink, field, row, uniqueSuffix } from './helpers'

test.describe('Webhook管理', () => {
  test('Webhook一覧が表示され、新規登録できる', async ({ page }) => {
    const name = `E2E連携先${uniqueSuffix()}`
    await page.goto('/webhooks')
    await expect(page.getByRole('heading', { name: 'Webhook管理' })).toBeVisible()

    await clickLink(page.getByRole('link', { name: '新規登録' }), '**/webhooks/new')
    await field(page, '名前').fill(name)
    await field(page, 'URL').fill('https://example.com/e2e-hook')
    await page.getByLabel(/商品を作成/).check()
    await page.getByRole('button', { name: '登録する' }).click()

    // 登録後は詳細画面に遷移し、シークレットと対象イベントが表示される
    await expect(page.getByRole('heading', { name: 'Webhook詳細' })).toBeVisible()
    await expect(page.getByText('シークレットを再発行')).toBeVisible()
    await expect(page.getByText('商品を作成（product.created）')).toBeVisible()

    await page.goto('/webhooks')
    await expect(row(page, name)).toContainText('https://example.com/e2e-hook')
    await expect(row(page, name)).toContainText('有効')
  })
})
