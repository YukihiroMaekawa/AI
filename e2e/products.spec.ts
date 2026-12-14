import { test, expect } from './fixtures'
import { clickLink, field, row, selectField } from './helpers'

test.describe('商品マスター', () => {
  test('シード商品に容積率と配送バッジが表示される', async ({ page }) => {
    await page.goto('/products')
    await expect(row(page, 'E2E-001')).toContainText('20（1箱5個まで）')
    await expect(row(page, 'E2E-MAIL').getByText('メール便', { exact: true })).toBeVisible()
    await expect(row(page, 'E2E-COOL').getByText('クール便', { exact: true })).toBeVisible()
  })

  test('商品を登録すると一覧に表示される（容積率・メール便フラグつき）', async ({ page }) => {
    const code = `E2E-P-${Date.now()}`
    await page.goto('/products')
    await clickLink(page.getByRole('link', { name: '新規登録' }), '**/products/new')
    await field(page, '商品コード').fill(code)
    await field(page, '商品名').fill('E2E登録テスト商品')
    await field(page, 'カテゴリ').fill('食品')
    await field(page, '重量（g）').fill('300')
    await field(page, '価格（税抜・円）').fill('1500')
    await selectField(page, '消費税率').selectOption({ label: '8%' })
    await field(page, '容積率（箱の容量100に対する1個の割合、1〜100）').fill('25')
    await page.getByText('メール便対応', { exact: true }).click()
    await page.getByRole('button', { name: '登録する' }).click()

    await expect(row(page, code)).toContainText('25（1箱4個まで）')
    await expect(row(page, code)).toContainText('1,500円（8%）')
    await expect(row(page, code).getByText('メール便')).toBeVisible()
  })

  test('割れ物・危険物フラグつきで登録すると一覧にバッジが表示され、絞り込める', async ({
    page,
  }) => {
    const code = `E2E-H-${Date.now()}`
    await page.goto('/products')
    await clickLink(page.getByRole('link', { name: '新規登録' }), '**/products/new')
    await field(page, '商品コード').fill(code)
    await field(page, '商品名').fill('E2E危険物テスト商品')
    await field(page, 'カテゴリ').fill('化学品')
    await field(page, '重量（g）').fill('500')
    await page.getByText('割れ物', { exact: true }).click()
    await page.getByText('危険物', { exact: true }).click()
    await page.getByRole('button', { name: '登録する' }).click()

    await expect(row(page, code).getByText('割れ物', { exact: true })).toBeVisible()
    await expect(row(page, code).getByText('危険物', { exact: true })).toBeVisible()

    await page.getByText('危険物のみ', { exact: true }).click()
    await page.getByRole('button', { name: '検索' }).click()
    await expect(row(page, code)).toBeVisible()
    await expect(page.getByText('E2E-001')).toHaveCount(0)
  })

  test('商品画像をアップロードすると一覧にサムネイルが表示される', async ({ page }) => {
    const code = `E2E-IMG-${Date.now()}`
    await page.goto('/products')
    await clickLink(page.getByRole('link', { name: '新規登録' }), '**/products/new')
    await field(page, '商品コード').fill(code)
    await field(page, '商品名').fill('E2E画像テスト商品')
    await field(page, 'カテゴリ').fill('食品')
    await field(page, '重量（g）').fill('100')
    await page.locator('input[type="file"]').setInputFiles('spec/fixtures/files/product.png')
    await page.getByRole('button', { name: '登録する' }).click()

    await expect(
      row(page, code).getByRole('img', { name: 'E2E画像テスト商品の画像' }),
    ).toBeVisible()
  })

  test('商品コードで検索できる', async ({ page }) => {
    await page.goto('/products')
    await field(page, '商品コード').fill('E2E-MAIL')
    await page.getByRole('button', { name: '検索' }).click()
    await expect(row(page, 'E2E-MAIL')).toBeVisible()
    await expect(page.getByText('E2E-001 E2E通常商品')).toHaveCount(0)
  })
})
