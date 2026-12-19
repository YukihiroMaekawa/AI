import { expect, test } from './fixtures'

test.describe('需要予測', () => {
  test('予測期間を変更し、不足商品のみ表示できる', async ({ page }) => {
    await page.goto('/demand_forecast_report')
    await expect(page.getByRole('heading', { name: '需要予測' })).toBeVisible()
    await expect(page.getByRole('columnheader', { name: '発注目安' })).toBeVisible()
    await expect(page.getByText('週別売上実績')).toBeVisible()
    await page.screenshot({
      path: 'docs/manual/images/106-demand-forecast-report.png',
      fullPage: true,
    })
    await page.getByText('14日', { exact: true }).click()
    await expect(page).toHaveURL(/period_days=14/)
    await expect(page.getByRole('radio', { name: '14日' })).toBeChecked()
    await expect(page.getByRole('checkbox')).not.toBeChecked()
    await page.getByLabel('不足が見込まれる商品').click()
    await expect(page).toHaveURL(/shortage_only=true/)
    await expect(page.getByRole('checkbox')).toBeChecked()
    await expect(page.getByRole('link', { name: 'CSVダウンロード' })).toBeVisible()
  })
})
