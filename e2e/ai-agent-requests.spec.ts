import { test, expect } from './fixtures'

test.describe('AIエージェント申請', () => {
  test('人が配送通知案を承認すると未送信の下書きが作成される', async ({ page }, testInfo) => {
    await page.goto('/ai_agent_requests')

    await expect(page.getByRole('heading', { name: 'AIエージェント申請' })).toBeVisible()
    await page
      .getByRole('row', { name: /配送遅延通知下書き/ })
      .getByRole('link')
      .click()
    await expect(page.getByText('E2E顧客様')).toBeVisible()
    await expect(page.getByRole('button', { name: '承認して下書きを作成' })).toBeVisible()
    await page.screenshot({ path: testInfo.outputPath('ai-agent-requests.png'), fullPage: true })

    page.once('dialog', (dialog) => dialog.accept())
    await page.getByRole('button', { name: '承認して下書きを作成' }).click()

    await expect(page.getByText('実行済み')).toBeVisible()
    await expect(page.getByText('作成した通知下書き（送信していません）')).toBeVisible()
  })
})
