import { test, expect } from './fixtures'
import { row, seed } from './helpers'

test('設定に一致した同梱物を箱割りし、ピッキングリストと伝票で確認できる', async ({ page }) => {
  await page.goto('/packing_insert_settings/new')
  await page.getByLabel('対象の種類', { exact: true }).selectOption({ label: '商品' })
  await page
    .getByLabel('対象', { exact: true })
    .selectOption({ label: 'E2E-INSERT-ORDER E2E同梱条件対象' })
  await page
    .getByLabel('同梱物', { exact: true })
    .selectOption({ label: 'E2E-INSERT E2E同梱チラシ' })
  await page.getByLabel('数量', { exact: true }).fill('2')
  await page.getByRole('button', { name: '登録する' }).click()
  await expect(page.getByText('E2E-INSERT E2E同梱チラシ × 2')).toBeVisible()

  await page.goto('/packings')
  await row(page, seed.orders.insertion).getByRole('button', { name: '箱割りする' }).click()
  await expect(page.getByText(/箱割りしました/)).toBeVisible()

  await page.goto('/slip_exports')
  await page.locator('tbody tr').first().getByRole('link', { name: 'ピッキングリスト' }).click()
  await expect(page).toHaveURL(/\/slip_exports\/\d+\/picking_list/)
  await expect(page.getByText('E2E-INSERT E2E同梱チラシ', { exact: true })).toBeVisible()
  await expect(page.getByText('同梱物', { exact: true })).toBeVisible()
  await expect(page.getByText('2', { exact: true })).toBeVisible()

  await page.goto('/packings')
  await row(page, seed.orders.insertion).getByRole('link', { name: /DSP-/ }).first().click()
  await expect(page.getByText('E2E-INSERT E2E同梱チラシ', { exact: true })).toBeVisible()
  await expect(page.getByText('同梱物', { exact: true })).toBeVisible()
})
