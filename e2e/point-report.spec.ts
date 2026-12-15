import { expect, test } from './fixtures'

test.describe('ポイントレポート', () => {
  test('負債・増減・期限別残高・ランク分布を表示し、粒度を切り替えられる', async ({ page }) => {
    await page.goto('/point_report')
    await expect(page.getByRole('heading', { name: 'ポイントレポート' })).toBeVisible()
    await expect(page.getByText('未使用残高合計')).toBeVisible()
    await expect(page.getByRole('heading', { name: '期間中の増減' })).toBeVisible()
    await expect(page.getByRole('columnheader', { name: '失効率' })).toBeVisible()
    await expect(page.getByRole('heading', { name: '有効期限別残高' })).toBeVisible()
    await expect(page.getByRole('heading', { name: '顧客ランク分布' })).toBeVisible()
    await expect(page.getByRole('cell', { name: 'ランク1' })).toBeVisible()

    await page.getByText('月別', { exact: true }).click()
    await expect(page).toHaveURL(/granularity=month/)
    await expect(page.getByRole('link', { name: 'CSVダウンロード' })).toBeVisible()
  })
})
