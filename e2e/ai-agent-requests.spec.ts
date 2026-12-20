import { test, expect } from './fixtures'

test.describe('AIエージェント申請', () => {
  test('トラック購入案の詳細を確認する', async ({ page }) => {
    await page.goto('/ai_agent_requests')

    await page
      .getByRole('row', { name: /E2ESUB E2Eサブ倉庫のトラック購入申請/ })
      .getByRole('link')
      .click()

    await expect(page.getByText('車種: 2t')).toBeVisible()
    await expect(page.getByText('台数: 1台')).toBeVisible()
    await expect(page.getByText('所属倉庫: E2ESUB E2Eサブ倉庫')).toBeVisible()
    await expect(page.getByText(/理由: 30日間のトラック過不足予測/)).toBeVisible()
    await expect(page.getByRole('button', { name: '承認してトラック購入を発注' })).toBeVisible()
    await page.screenshot({
      path: 'docs/manual/images/115-ai-truck-purchase-request.png',
      fullPage: true,
    })
  })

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
