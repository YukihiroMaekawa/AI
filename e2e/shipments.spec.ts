import { test, expect } from '@playwright/test'
import { acceptDialogs, clickLink, gotoSlip, inspectBox, row, seed } from './helpers'

test.describe('出庫登録', () => {
  const boxes = seed.boxes[seed.orders.packed]

  test('出庫待ちの箱が伝票番号ごとに表示される', async ({ page }) => {
    await page.goto('/shipments')
    for (const box of boxes) {
      await expect(row(page, box.slip_number)).toBeVisible()
    }
    await expect(page.getByText('出庫待ち（引当済み）')).toBeVisible()
  })

  test('検品が終わっていない箱は一括出庫の対象に選べない', async ({ page }) => {
    await page.goto('/shipments')
    for (const box of boxes) {
      await expect(row(page, box.slip_number).getByRole('checkbox')).toHaveCount(0)
    }
    await expect(page.getByRole('button', { name: /一括出庫/ })).toBeDisabled()
  })

  test('検品していない箱は出庫できない', async ({ page }) => {
    acceptDialogs(page)
    const box = boxes[1] // 2箱目（1箱目と同じ引当を共有し、この時点では未検品）
    await page.goto('/shipments')
    await clickLink(
      row(page, box.slip_number).getByRole('link', { name: '出庫登録' }),
      /\/shipment_boxes\/\d+\/shipment/,
    )
    // 検品未完了の箱は警告が表示され、出庫確定ボタンが無効化される
    await expect(page.getByText(/検品が完了していません/)).toBeVisible()
    await expect(page.getByRole('button', { name: '出庫を確定する' })).toBeDisabled()
    // 警告内の「検品」リンクから箱の検品画面へ遷移できる
    await page.getByRole('link', { name: '検品' }).click()
    await expect(page).toHaveURL(/\/shipment_boxes\/\d+\/inspection$/)
    await expect(page.getByRole('heading', { name: '検品' })).toBeVisible()
  })

  test('全ての箱を出庫すると注文が出荷済になる', async ({ page }) => {
    acceptDialogs(page)
    for (const box of boxes) {
      await gotoSlip(page, box.slip_number)
      await inspectBox(page, box)
      await page.goto('/shipments')
      await clickLink(
        row(page, box.slip_number).getByRole('link', { name: '出庫登録' }),
        /\/shipment_boxes\/\d+\/shipment/,
      )
      await page.getByRole('button', { name: '出庫を確定する' }).click()
      await expect(page.getByText('出庫待ち（引当済み）')).toBeVisible()
    }
    await page.goto('/orders')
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
