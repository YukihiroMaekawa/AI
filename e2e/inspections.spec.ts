import { test, expect } from '@playwright/test'
import { gotoSlip, inspectBox, seed } from './helpers'

test.describe('検品', () => {
  const box = seed.boxes[seed.orders.packed_inspection][0]

  test('別の注文のQRコードは検品NGになる', async ({ page }) => {
    await gotoSlip(page, box.slip_number)
    await page.getByRole('link', { name: '検品する' }).click()
    const foreign = box.payloads[0].replace(seed.orders.packed_inspection, 'OTHER-ORDER-999')
    await page.getByPlaceholder('QRコードの内容を手入力（CHK1:...）').fill(foreign)
    await page.getByRole('button', { name: '照合する' }).click()
    await expect(page.getByText('別の注文のQRコードです')).toBeVisible()
  })

  test('QRコードを照合すると検品が完了する', async ({ page }) => {
    await gotoSlip(page, box.slip_number)
    await inspectBox(page, box)
  })
})
