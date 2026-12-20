import { expect, test } from './fixtures'
import { clickLink, row, uniqueSuffix } from './helpers'

test.describe('ドライバー勤務・車両点検', () => {
  test('点検項目を管理し、日別・月別の勤務レポートを表示できる', async ({ page }) => {
    const itemName = `E2E点検-${uniqueSuffix()}`

    await page.goto('/vehicle_inspection_items')
    await page.screenshot({
      path: test.info().outputPath('vehicle-inspection-items.png'),
      fullPage: true,
    })
    await clickLink(page.getByRole('link', { name: '新規登録' }), '**/vehicle_inspection_items/new')
    await page.screenshot({
      path: test.info().outputPath('vehicle-inspection-items-new.png'),
      fullPage: true,
    })
    await page.getByRole('textbox', { name: '点検項目' }).fill(itemName)
    await page.getByRole('textbox', { name: '表示順' }).fill('10')
    await page.getByRole('button', { name: '登録する' }).click()
    await expect(row(page, itemName)).toContainText('有効')

    await row(page, itemName).getByRole('link', { name: '編集' }).click()
    await page.screenshot({
      path: test.info().outputPath('vehicle-inspection-items-edit.png'),
      fullPage: true,
    })
    await page.getByRole('textbox', { name: '点検項目' }).fill(`${itemName}-更新`)
    await page.getByRole('button', { name: '更新する' }).click()
    await expect(row(page, `${itemName}-更新`)).toBeVisible()

    await page.goto('/driver_work_reports?period=day&date=2026-12-20')
    await page.screenshot({
      path: test.info().outputPath('driver-work-reports-day.png'),
      fullPage: true,
    })
    await expect(page.getByRole('heading', { name: 'ドライバー勤務・車両点検' })).toBeVisible()
    await expect(page.getByText('勤務時間合計')).toBeVisible()

    await page.goto('/driver_work_reports?period=month&date=2026-12-20')
    await page.screenshot({
      path: test.info().outputPath('driver-work-reports-month.png'),
      fullPage: true,
    })
    await expect(page.getByText('対象期間の勤務記録がありません')).toBeVisible()

    await page.goto('/vehicle_inspection_items')
    page.once('dialog', (dialog) => dialog.accept())
    await row(page, `${itemName}-更新`).getByRole('button', { name: '削除' }).click()
    await expect(row(page, `${itemName}-更新`)).toHaveCount(0)
  })
})
