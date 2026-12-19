import { expect, test } from './fixtures'
import { acceptDialogs, field, gotoList, row, seed, selectField, uniqueSuffix } from './helpers'

test.describe('問い合わせ管理', () => {
  test('問い合わせを登録してやり取りし、対応中から完了にできる', async ({ page }) => {
    const suffix = uniqueSuffix()
    acceptDialogs(page)
    const subject = `荷物が届きません${suffix}`

    await page.goto('/inquiries/new')
    await field(page, '件名').fill(subject)
    await field(page, '問い合わせ元氏名').fill('E2E山田')
    await field(page, '連絡先').fill('090-0000-0001')
    await selectField(page, '分類').selectOption({ label: '配送について' })
    await field(page, '関連注文番号').fill(seed.orders.pending)
    await field(page, '問い合わせ内容').fill('昨日届くはずの荷物が届いていません')
    await page.getByRole('button', { name: '登録する' }).click()

    // 詳細画面（チャット形式スレッド）へ遷移し、最初の発言と未対応バッジが出る
    await expect(page.getByRole('heading', { name: subject })).toBeVisible()
    await expect(page.getByText('未対応', { exact: true })).toBeVisible()
    await expect(page.getByText('昨日届くはずの荷物が届いていません')).toBeVisible()
    await expect(page.getByText(seed.orders.pending)).toBeVisible()

    // E2E環境では GEMINI_API_KEY 未設定のため、AI返信下書きは無効表示
    await expect(page.getByRole('button', { name: 'AIで返信下書きを作る' })).toBeDisabled()
    await expect(page.getByText(/GEMINI_API_KEY が設定されていない/)).toBeVisible()

    // 対応者として返信を記録する
    await selectField(page, '発言者').selectOption({ label: '対応者' })
    await field(page, 'メッセージ').fill('配送状況を確認します')
    await page.getByRole('button', { name: '送信' }).click()
    await expect(page.getByText('配送状況を確認します')).toBeVisible()

    // 対応開始→完了
    await page.getByRole('button', { name: '対応開始' }).click()
    await expect(page.getByText('対応中', { exact: true })).toBeVisible()

    await page.getByRole('button', { name: '完了にする' }).click()
    await expect(page.getByText('完了', { exact: true })).toBeVisible()

    // 一覧でも完了として表示される
    await gotoList(page, '/inquiries', { keyword: subject })
    await expect(row(page, subject)).toContainText('完了')
    await expect(row(page, subject)).toContainText('配送について')
  })
})
