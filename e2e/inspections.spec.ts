import { test } from '@playwright/test'
import { gotoSlip, inspectBox, seed } from './helpers'

test.describe('検品', () => {
  const box = seed.boxes[seed.orders.packed_inspection][0]

  test('伝票QRと棚QRを照合すると検品が完了する', async ({ page }) => {
    await gotoSlip(page, box.slip_number)
    await inspectBox(page, box)
  })
})
