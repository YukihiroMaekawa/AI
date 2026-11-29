import { test, expect } from '@playwright/test'
import fs from 'node:fs'
import { gotoSlip, seed } from './helpers'

test.describe('配送伝票', () => {
  const boxes = seed.boxes[seed.orders.packed]

  test('伝票に伝票番号・配送種別・お届け先・明細が表示される', async ({ page }) => {
    const box = boxes[0]
    await gotoSlip(page, box.slip_number)
    await expect(page.getByText(box.slip_number)).toBeVisible()
    await expect(page.getByText(seed.orders.packed)).toBeVisible()
    await expect(page.getByText('配送種別: 通常')).toBeVisible()
    await expect(page.getByText('E2E太郎')).toBeVisible()
    await expect(page.getByText('E2E通常商品')).toBeVisible()
  })

  test('メール便の伝票は種別がメール便になる', async ({ page }) => {
    const mailBox = boxes.find((b) => b.delivery_type === 'mail')!
    await gotoSlip(page, mailBox.slip_number)
    await expect(page.getByText('配送種別: メール便')).toBeVisible()
    await expect(page.getByText('E2Eメール便商品')).toBeVisible()
  })

  test('PDFをダウンロードできる', async ({ page }) => {
    const box = boxes[0]
    await gotoSlip(page, box.slip_number)
    const [download] = await Promise.all([
      page.waitForEvent('download'),
      page.getByRole('link', { name: 'PDFをダウンロード' }).click(),
    ])
    expect(download.suggestedFilename()).toContain(box.slip_number)
    const filePath = await download.path()
    expect(fs.statSync(filePath!).size).toBeGreaterThan(5_000)
  })
})
