import { test, expect } from './fixtures'

// AIアシスタント照会チャット。E2E環境では GEMINI_API_KEY を設定しないため、
// 無効表示と送信不可のハッピーパスだけを確認する
// （回答生成の検証は RSpec 側で Gemini をスタブして行う）
test.describe('AIアシスタント', () => {
  test('キー未設定時は無効表示で送信できない', async ({ page }) => {
    await page.goto('/ai_assistant')

    await expect(page.getByRole('heading', { name: 'AIアシスタント' })).toBeVisible()
    await expect(page.getByText('AIアシスタントは無効です')).toBeVisible()
    await expect(page.getByText(/GEMINI_API_KEY が設定されていない/)).toBeVisible()
    await expect(page.getByLabel('質問')).toBeDisabled()
    await expect(page.getByRole('button', { name: '送信' })).toBeDisabled()
    await expect(page.getByText('会話履歴はまだありません')).toBeVisible()
    // 質問サジェストは表示されるが、キー未設定時は送信できない
    await expect(page.getByRole('button', { name: '返品の手順を教えて' })).toBeDisabled()
  })

  test('AI定期レポートを閲覧でき、キー未設定時は生成できない', async ({ page }) => {
    await page.goto('/ai_weekly_reports')

    await expect(page.getByRole('heading', { name: 'AI定期レポート' })).toBeVisible()
    await expect(page.getByText('AI定期レポートは無効です')).toBeVisible()
    await expect(page.getByText('E2E用の週次要約です')).toBeVisible()
    await expect(page.getByText('売上（税込）')).toBeVisible()
    await expect(page.getByRole('button', { name: '今すぐ生成' })).toBeDisabled()
  })

  test('異常検知が表示され、キー未設定時は原因候補を生成できない', async ({ page }) => {
    await page.goto('/ai_assistant')

    await expect(page.getByText('異常検知')).toBeVisible()
    await expect(page.getByText('決済失敗の急増')).toBeVisible()
    await expect(page.getByText(/直近7日で3件/)).toBeVisible()
    await expect(page.getByRole('button', { name: '原因候補をAIに説明させる' })).toBeDisabled()
  })
})
