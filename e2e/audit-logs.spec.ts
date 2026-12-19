import { test, expect } from './fixtures'
import { acceptDialogs, row, createProduct, gotoList, uniqueSuffix } from './helpers'

// 監査ログの E2E。画面操作（商品登録）が監査ログに記録され、
// 監査ログ画面で機能を指定して検索できることを確認する。
test.describe('監査ログ', () => {
  test('商品登録が記録され、機能で絞り込んで確認できる', async ({ page }) => {
    acceptDialogs(page)
    const code = `E2E-AUDIT-${uniqueSuffix()}`
    await createProduct(page, code, 'E2E監査テスト商品')

    await page.goto('/audit_logs')
    await expect(page.getByRole('heading', { name: 'PostgreSQL監査ログ' })).toBeVisible()

    // 機能=商品 で絞り込むと、登録した商品の作成記録が対象として表示される
    await page.getByLabel('機能').selectOption('products')
    await page.getByRole('button', { name: '検索' }).click()
    const entry = row(page, `商品 ${code}`)
    await expect(entry).toBeVisible()
    await expect(entry).toContainText('画面')
    await expect(entry).toContainText('作成')
    await expect(entry).toContainText('成功')

    // 後片付け: 作成した商品を削除し、後続の spec（ダッシュボードの品目数など）が
    // シード直後の状態を前提にできるようにする
    await gotoList(page, '/products', { code })
    await row(page, code).getByRole('button', { name: '削除' }).click()
    await expect(row(page, code)).toHaveCount(0)
  })
})
