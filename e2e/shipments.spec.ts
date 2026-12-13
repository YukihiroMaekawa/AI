import { test, expect } from '@playwright/test'
import { acceptDialogs, clickLink, gotoSlip, inspectBox, row, seed, gotoList } from './helpers'

test.describe('出庫登録', () => {
  const boxes = seed.boxes[seed.orders.packed]

  test('出庫待ちの箱が伝票番号ごとに表示される', async ({ page }) => {
    await page.goto('/shipments')
    for (const box of boxes) {
      await expect(row(page, box.slip_number)).toBeVisible()
    }
    await expect(page.getByText('出庫待ち（引当済み）')).toBeVisible()
  })

  test('全ての箱を出庫すると注文が出荷済になる', async ({ page }) => {
    acceptDialogs(page)
    for (const [index, box] of boxes.entries()) {
      await gotoSlip(page, box.slip_number)
      await inspectBox(page, box)
      await page.goto('/shipments')
      await clickLink(
        row(page, box.slip_number).getByRole('link', { name: '出庫登録' }),
        /\/shipment_boxes\/\d+\/shipment/,
      )
      await page.getByRole('button', { name: '出庫を確定する' }).click()
      await expect(page.getByText('出庫待ち（引当済み）')).toBeVisible()
      if (index === 0) {
        // 一部の箱だけ出庫した間は注文が一部出荷済みになる
        await gotoList(page, '/orders', { order_number: seed.orders.packed })
        await expect(
          row(page, seed.orders.packed).getByText('一部出荷済み', { exact: true }),
        ).toBeVisible()
      }
    }
    await gotoList(page, '/orders', { order_number: seed.orders.packed })
    const target = row(page, seed.orders.packed)
    await expect(target.getByText('出荷済')).toBeVisible()
    // 出荷済みの箱には伝票番号で検索する追跡リンク（ヤマト運輸）が出る
    await page.goto('/shipments')
    const tracking = row(page, boxes[0].slip_number).getByRole('link', {
      name: '配送状況を確認',
    })
    await expect(tracking).toBeVisible()
    await expect(tracking).toHaveAttribute(
      'href',
      `https://jizen.kuronekoyamato.co.jp/jizen/servlet/crjz.b.NQ0010?id=${boxes[0].slip_number}`,
    )
  })
})
