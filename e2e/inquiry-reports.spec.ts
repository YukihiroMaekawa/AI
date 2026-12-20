import { expect, test } from './fixtures'
import { field, selectField, uniqueSuffix } from './helpers'

test.describe('問い合わせ分析', () => {
  test('分類・推移・発言数・滞留を表示し、粒度を切り替えられる', async ({ page }) => {
    const subject = `分析対象の問い合わせ${uniqueSuffix()}`

    await page.goto('/inquiries/new')
    await field(page, '件名').fill(subject)
    await field(page, '問い合わせ元氏名').fill('E2E分析')
    await selectField(page, '分類').selectOption({ label: '配送について' })
    await field(page, '問い合わせ内容').fill('荷物が届きません')
    await page.getByRole('button', { name: '登録する' }).click()
    await expect(page.getByRole('heading', { name: subject })).toBeVisible()

    await page.goto('/inquiry_report')
    await expect(page.getByRole('heading', { name: '問い合わせ分析' })).toBeVisible()
    await expect(page.getByRole('heading', { name: '顧客の声のAI分析' })).toBeVisible()
    await expect(page.getByText('GEMINI_API_KEY が未設定のため、AI分析は無効です。')).toBeVisible()
    await expect(page.getByText('受付件数', { exact: true })).toBeVisible()
    await expect(page.getByRole('columnheader', { name: '平均対応時間' })).toBeVisible()
    await expect(page.getByRole('heading', { name: '分類別' })).toBeVisible()
    await expect(page.getByRole('cell', { name: '配送について' }).first()).toBeVisible()
    await expect(page.getByRole('heading', { name: '受付件数の推移' })).toBeVisible()
    await expect(page.getByRole('heading', { name: '発言数の分布' })).toBeVisible()
    await expect(page.getByRole('heading', { name: '未対応の滞留日数' })).toBeVisible()
    await expect(page.getByRole('heading', { name: '滞留の長い未対応' })).toBeVisible()
    await expect(page.getByRole('link', { name: subject })).toBeVisible()

    await page.getByText('月別', { exact: true }).click()
    await expect(page).toHaveURL(/granularity=month/)
    await expect(page.getByRole('link', { name: 'CSVダウンロード' })).toBeVisible()
  })
})
