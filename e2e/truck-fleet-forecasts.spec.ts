import { expect, test } from './fixtures'

test.describe('トラック過不足予測', () => {
  test('需要に基づく所属倉庫変更を提案して適用する', async ({ page }) => {
    await page.goto('/truck_fleet_forecast')
    await expect(page.getByRole('heading', { name: 'トラック過不足予測' })).toBeVisible()
    await expect(page.getByText('E2ESUB E2Eサブ倉庫').first()).toBeVisible()
    await expect(page.getByText('E2E-TRUCK-DISPATCH')).toBeVisible()
    await page.screenshot({
      path: 'docs/manual/images/119-truck-fleet-forecast.png',
      fullPage: true,
    })

    page.once('dialog', (dialog) => void dialog.accept())
    await page.getByRole('button', { name: '所属倉庫を変更' }).click()
    await expect(page.getByText('E2E-TRUCK-DISPATCH の所属倉庫を変更しました')).toBeVisible()
    await expect(page.getByText('現在、移動できるトラックの提案はありません。')).toBeVisible()
  })
})
