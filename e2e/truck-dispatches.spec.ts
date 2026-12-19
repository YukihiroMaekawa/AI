import { expect, test } from './fixtures'
import { seed } from './helpers'

test.describe('配車最適化', () => {
  test('出庫済み箱の提案を確認してトラック割り当てを確定する', async ({ page }) => {
    await page.goto(`/truck_dispatches?delivery_date=${seed.dispatch.delivery_date}`)
    await expect(page.getByRole('heading', { name: '配車最適化' })).toBeVisible()
    await expect(page.getByText(seed.dispatch.slip_number)).toBeVisible()
    await expect(page.getByRole('img', { name: /訪問順模式図/ })).toBeVisible()
    await page.screenshot({ path: 'docs/manual/images/truck-dispatches.png', fullPage: true })

    await page.getByRole('combobox', { name: 'E2E太郎の割当トラック' }).click()
    await page.getByRole('option', { name: /E2E-TRUCK-EXISTING/ }).click()
    await expect(page.getByText(/訪問 5 ·/)).toBeVisible()

    await page.getByRole('button', { name: /配車を確定する/ }).click()

    await expect(page.getByText('1箱の配車を確定しました')).toBeVisible()
    await expect(page.getByText('この配送予定日の未配車箱はありません。')).toBeVisible()

    await page.goto('/shipments')
    await expect(
      page.getByRole('row', {
        name: new RegExp(`${seed.dispatch.slip_number}.*トラック E2E-TRUCK-EXISTING`),
      }),
    ).toBeVisible()
  })
})
