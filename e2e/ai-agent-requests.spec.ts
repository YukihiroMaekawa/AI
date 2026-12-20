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

  test('在庫移動案を確認して承認する', async ({ page }) => {
    await page.goto('/ai_agent_requests')

    await page
      .getByRole('row', { name: /E2E-001 .*在庫移動申請/ })
      .getByRole('link')
      .click()

    await expect(page.getByText(/移動元: E2EFAR E2E出荷口遠く \/ 棚001/)).toBeVisible()
    await expect(page.getByText(/移動先: E2ENEAR E2E出荷口近く \/ 棚001/)).toBeVisible()
    await expect(page.getByText(/数量: 5個/)).toBeVisible()
    await expect(page.getByText(/理由: 直近90日間の純出荷量4個でA分類/)).toBeVisible()
    await expect(page.getByRole('button', { name: '承認して棚を移動' })).toBeVisible()
    await page.screenshot({
      path: 'docs/manual/images/120-ai-stock-move-request.png',
      fullPage: true,
    })

    page.once('dialog', (dialog) => dialog.accept())
    await page.getByRole('button', { name: '承認して棚を移動' }).click()

    await expect(page.getByText('実行済み')).toBeVisible()
    await expect(page.getByText('在庫を移動しました')).toBeVisible()
    await expect(page.getByText('移動先在庫')).toBeVisible()
  })

  test('人が配送通知案を確認して承認すると顧客通知が開始される', async ({ page }) => {
    await page.goto('/ai_agent_requests')

    await expect(page.getByRole('heading', { name: 'AIエージェント申請' })).toBeVisible()
    await page
      .getByRole('row', { name: /配送遅延通知下書き/ })
      .getByRole('link')
      .click()
    await expect(
      page.getByText('配送遅延をお詫びいたします。現在、配送状況を確認しております。'),
    ).toBeVisible()
    await expect(page.getByText(/申請理由: 配送予定日/)).toBeVisible()
    await expect(page.getByRole('button', { name: '承認して顧客へ通知' })).toBeVisible()
    await page.screenshot({
      path: 'docs/manual/images/121-ai-customer-notification-request.png',
      fullPage: true,
    })

    page.once('dialog', (dialog) => dialog.accept())
    await page.getByRole('button', { name: '承認して顧客へ通知' }).click()

    await expect(page.getByText('実行済み')).toBeVisible()
    await expect(page.getByText('顧客への配送遅延通知を開始しました')).toBeVisible()
    await expect(page.getByText('通知配信の詳細')).toBeVisible()
  })
})
