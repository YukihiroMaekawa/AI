import { test, expect } from '@playwright/test'
import { clickLink, gotoSlip, inspectBox, seed } from './helpers'

test.describe('検品', () => {
  const box = seed.boxes[seed.orders.packed_inspection][0]

  const slipInput = (page: import('@playwright/test').Page) =>
    page.getByPlaceholder('伝票QRコードの内容を手入力（CHK1:...）')
  const shelfInput = (page: import('@playwright/test').Page) =>
    page.getByPlaceholder('棚QRコードの内容を手入力（SHELF1:...）')

  test('別の注文の伝票QRは検品NGになる', async ({ page }) => {
    await gotoSlip(page, box.slip_number)
    await clickLink(
      page.getByRole('link', { name: '検品する' }),
      /\/shipment_boxes\/\d+\/inspection/,
    )
    const foreign = box.payloads[0].replace(seed.orders.packed_inspection, 'OTHER-ORDER-999')
    await slipInput(page).fill(foreign)
    await shelfInput(page).fill(box.shelf_payloads[0])
    await page.getByRole('button', { name: '照合する' }).click()
    await expect(page.getByText('別の注文のQRコードです')).toBeVisible()
  })

  test('棚QRが別の棚だと検品NGになる', async ({ page }) => {
    await gotoSlip(page, box.slip_number)
    await clickLink(
      page.getByRole('link', { name: '検品する' }),
      /\/shipment_boxes\/\d+\/inspection/,
    )
    // 同じロケーションのもう一方の棚（seed に実在する棚）のQRに差し替える
    const correct = box.shelf_payloads[0]
    const wrongShelf = correct.endsWith(':001')
      ? correct.replace(/:001$/, ':002')
      : correct.replace(/:002$/, ':001')
    await slipInput(page).fill(box.payloads[0])
    await shelfInput(page).fill(wrongShelf)
    await page.getByRole('button', { name: '照合する' }).click()
    await expect(page.getByText('棚が一致しません')).toBeVisible()
  })

  test('伝票QRと棚QRを照合すると検品が完了する', async ({ page }) => {
    await gotoSlip(page, box.slip_number)
    await inspectBox(page, box)
  })
})
