import { expect, test } from './fixtures'
import { seed } from './helpers'

test.describe('配車最適化', () => {
  test('出庫済み箱の提案を確認してトラック割り当てを確定する', async ({ page }) => {
    await page.goto(`/truck_dispatches?delivery_date=${seed.dispatch.delivery_date}`)
    await expect(page.getByRole('heading', { name: '配車最適化' })).toBeVisible()
    await expect(page.getByText(seed.dispatch.slip_number)).toBeVisible()
    await expect(page.getByRole('img', { name: /訪問順模式図/ }).first()).toBeVisible()
    await page.screenshot({ path: 'docs/manual/images/truck-dispatches.png', fullPage: true })

    await page.getByRole('combobox', { name: 'E2E太郎の割当トラック' }).click()
    await page.getByRole('option', { name: /E2E-TRUCK-EXISTING/ }).click()
    const dispatchedStop = page.getByText(seed.dispatch.slip_number).locator('xpath=../../..')
    await expect(dispatchedStop.getByText(/訪問 \d+ ·/)).toBeVisible()

    await page.getByRole('button', { name: /配車を確定する/ }).click()

    await expect(page.getByText(/[1-9]\d*箱の配車を確定しました/)).toBeVisible()
    await expect(page.getByText(seed.dispatch.slip_number)).toHaveCount(0)

    await page.getByLabel('出発時刻').fill('11:00')
    await page.getByRole('button', { name: '到着時間帯を再計算' }).click()
    await expect(page.getByText(/[1-9]\d*件の到着時間帯を再計算しました/)).toBeVisible()

    await page.goto(`/orders?order_number=${seed.dispatch.order_number}`)
    const dispatchedOrderRow = page
      .getByRole('row')
      .filter({ has: page.getByText(seed.dispatch.order_number, { exact: true }) })
    await expect(dispatchedOrderRow.getByText(/到着予測:/)).toBeVisible()
    await page.goto(`/orders/${seed.dispatch.order_id}/edit`)
    await expect(page.getByText(/予測到着時間帯:/)).toBeVisible()
    await page.screenshot({
      path: 'docs/manual/images/order-arrival-window.png',
      fullPage: true,
    })

    await page.goto('/shipments')
    await expect(
      page.getByRole('row', {
        name: new RegExp(`${seed.dispatch.slip_number}.*トラック E2E-TRUCK-EXISTING`),
      }),
    ).toBeVisible()
  })
})
