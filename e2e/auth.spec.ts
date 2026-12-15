import { expect, test } from '@playwright/test'
import { uniqueSuffix } from './helpers'

// ログイン・ユーザー管理・ロール権限のハッピーパス。
// 未ログイン状態から始めるため fixtures のログイン済み test は使わない
test('未ログインではログイン画面へ誘導され、ログインしてユーザーとロールを管理できる', async ({
  page,
}) => {
  await page.goto('/products')
  await expect(page).toHaveURL(/\/login$/)

  await page.getByLabel('メールアドレス').fill('admin@example.com')
  await page.getByLabel('パスワード', { exact: true }).fill('admin1234')
  await page.getByRole('button', { name: 'ログイン' }).click()
  await page.waitForURL('**/products')

  // ロール権限: カスタムロールを作り、画面権限を設定する
  const suffix = uniqueSuffix()
  const roleName = `出荷担当${suffix}`
  await page.goto('/roles')
  await page.getByRole('link', { name: '新規登録' }).click()
  await page.waitForURL('**/roles/new')
  await page.locator('main').getByLabel('ロール名').fill(roleName)
  await page.getByLabel('ダッシュボードの参照権限').check()
  await page.getByLabel('注文の参照権限').check()
  await page.getByLabel('注文の編集権限').check()
  await page.getByRole('button', { name: '登録する' }).click()
  await page.waitForURL('**/roles')
  await expect(page.locator('tr', { hasText: roleName })).toBeVisible()

  // 管理者ロールは全画面チェック済み・編集不可で表示される
  await page.goto('/roles')
  const adminRow = page.locator('tr', { hasText: '管理者' }).first()
  await adminRow.getByRole('link', { name: '権限を見る' }).click()
  await page.waitForURL(/\/roles\/\d+\/edit/)
  await expect(
    page.getByText('管理者ロールは全画面・全操作が可能で、編集できません。'),
  ).toBeVisible()
  await expect(page.getByLabel('ユーザー管理の参照権限')).toBeChecked()
  await expect(page.getByLabel('ユーザー管理の削除権限')).toBeChecked()
  await expect(page.getByLabel('ユーザー管理の参照権限')).toBeDisabled()

  // ユーザー管理: 作成したロールでユーザーを登録する
  const email = `staff${suffix.toLowerCase()}@example.com`
  await page.goto('/users/new')
  await page.locator('main').getByLabel('メールアドレス').fill(email)
  await page.locator('main').getByLabel('名前').fill('出荷担当者')
  await page.locator('main').getByLabel('ロール').selectOption({ label: roleName })
  await page.getByRole('button', { name: '登録する' }).click()
  await page.waitForURL('**/users')
  await expect(page.locator('tr', { hasText: email })).toBeVisible()
  await expect(page.locator('tr', { hasText: email })).toContainText('未認証')

  // プロフィール: ヘッダーのユーザー名から開き、名前変更と
  // パスワード再設定リンクの送信ができる
  await page.getByRole('link', { name: /管理者（管理者）/ }).click()
  await page.waitForURL('**/profile')
  await page.locator('main').getByLabel('名前').fill('管理者（変更後）')
  await page.getByRole('button', { name: '名前を変更する' }).click()
  await expect(page.getByText('名前を変更しました')).toBeVisible()
  await page.locator('main').getByLabel('名前').fill('管理者')
  await page.getByRole('button', { name: '名前を変更する' }).click()
  await expect(page.getByText('名前を変更しました')).toBeVisible()
  await page.locator('main').getByLabel('現在のパスワード').fill('admin1234')
  await page.getByRole('button', { name: '再設定リンクを送信する' }).click()
  await expect(page.getByText(/パスワード再設定リンクを .* へ送信しました/)).toBeVisible()

  // ログアウトすると再びログイン画面へ戻る
  await page.getByRole('button', { name: 'ログアウト' }).click()
  await page.waitForURL('**/login')
})
