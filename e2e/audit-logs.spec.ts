import { test, expect } from '@playwright/test'
import { acceptDialogs, field, row } from './helpers'

// 監査ログの E2E。画面操作（商品登録）が監査ログに記録され、
// 監査ログ画面で機能を指定して検索できることを確認する。
test.describe('監査ログ', () => {
  test('商品登録が記録され、機能で絞り込んで確認できる', async ({ page }) => {
    acceptDialogs(page)
    const code = `E2E-AUDIT-${Date.now() % 100000}`
    await page.goto('/products')
    await page.getByRole('link', { name: '新規登録' }).click()
    await field(page, '商品コード').fill(code)
    await field(page, '商品名').fill('E2E監査テスト商品')
    await field(page, 'カテゴリ').fill('食品')
    await field(page, '重量（g）').fill('300')
    // 遷移直後の最初の入力はフォームの状態に反映されないことがあるため入れ直す
    await field(page, '商品コード').fill(code)
    await page.getByRole('button', { name: '登録する' }).click()
    await expect(row(page, code)).toBeVisible()

    await page.goto('/audit_logs')
    await expect(page.getByRole('heading', { name: '監査ログ' })).toBeVisible()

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
    await page.goto('/products')
    await row(page, code).getByRole('button', { name: '削除' }).click()
    await expect(row(page, code)).toHaveCount(0)
  })

  test('監査ログ画面の閲覧自体は記録されない', async ({ page }) => {
    await page.goto('/audit_logs')
    await expect(page.getByRole('heading', { name: '監査ログ' })).toBeVisible()
    const countText = await page
      .getByText(/全\d+件/)
      .first()
      .textContent()

    // 再読み込みしても、監査ログ画面の閲覧では件数が増えない
    await page.reload()
    await expect(page.getByRole('heading', { name: '監査ログ' })).toBeVisible()
    await expect(page.getByText(/全\d+件/).first()).toHaveText(countText ?? '')
  })
})
