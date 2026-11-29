import { test, expect, type Page } from '@playwright/test'
import fs from 'node:fs'
import path from 'node:path'

const seed = JSON.parse(
  fs.readFileSync(path.resolve(process.cwd(), 'e2e/.seed.json'), 'utf-8'),
) as { order_number: string; payloads: string[] }

// フォームのラベルは htmlFor 未対応のため、ラベル文言の直後にある入力欄を引く
const field = (page: Page, label: string) =>
  page.locator(
    `xpath=//*[normalize-space(text())="${label}"]/following::*[self::input or self::textarea][1]`,
  )
const selectField = (page: Page, label: string) =>
  page.locator(`xpath=//*[normalize-space(text())="${label}"]/following::select[1]`)

test.describe('倉庫管理システム E2E', () => {
  test('商品を登録すると一覧に表示される', async ({ page }) => {
    const code = `E2E-P-${Date.now()}`
    await page.goto('/products')
    await page.getByRole('link', { name: '新規登録' }).click()
    await field(page, '商品コード').fill(code)
    await field(page, '商品名').fill('E2E登録テスト商品')
    await field(page, 'カテゴリ').fill('食品')
    await field(page, '重量（g）').fill('300')
    await page.getByRole('button', { name: '登録する' }).click()
    await expect(page.getByText(code)).toBeVisible()
    await expect(page.getByText('E2E登録テスト商品')).toBeVisible()
  })

  test('注文を登録して引当すると引当済みになる', async ({ page }) => {
    const orderNumber = `E2E-O-${Date.now()}`
    await page.goto('/orders')
    await page.getByRole('link', { name: '新規登録' }).click()
    await field(page, '注文番号').fill(orderNumber)
    await selectField(page, '商品').selectOption({ label: 'E2E-001 E2E商品' })
    await field(page, '個数').fill('5')
    await field(page, '出荷先名').fill('E2E花子')
    await field(page, '出荷先住所').fill('大阪府大阪市1-1-1')
    await field(page, '配送予定日').fill('2026-12-26')
    await page.getByRole('button', { name: '登録する' }).click()

    const row = page.locator('tr', { hasText: orderNumber })
    await expect(row).toBeVisible()
    page.on('dialog', (dialog) => void dialog.accept())
    await row.getByRole('link', { name: '引当', exact: true }).click()
    await page.getByRole('button', { name: '引当を確定する' }).click()
    // 確定後は注文一覧に戻り、ステータスが引当済みになる
    await expect(page.getByRole('heading', { name: '注文一覧' })).toBeVisible()
    await expect(page.locator('tr', { hasText: orderNumber }).getByText('引当済')).toBeVisible()
  })

  test('伝票を表示してQR検品を完了できる', async ({ page }) => {
    await page.goto('/orders')
    const row = page.locator('tr', { hasText: seed.order_number })
    await row.getByRole('link', { name: '伝票' }).click()

    await expect(page.getByText(/DSP-\d{8}-\d{6}/)).toBeVisible()
    await expect(page.getByText('ヤマト運輸')).toBeVisible()
    await expect(page.getByText('E2E太郎')).toBeVisible()

    await page.getByRole('link', { name: '検品する' }).click()
    const input = page.getByPlaceholder('QRコードの内容を手入力（CHK1:...）')
    for (const payload of seed.payloads) {
      await input.fill(payload)
      await page.getByRole('button', { name: '照合する' }).click()
      await expect(page.getByText(/検品OK/)).toBeVisible()
    }
    await expect(page.getByText('検品完了: 全ての明細が検品済みです')).toBeVisible()
  })

  test('別の注文のQRコードは検品NGになる', async ({ page }) => {
    await page.goto('/orders')
    const row = page.locator('tr', { hasText: seed.order_number })
    await row.getByRole('link', { name: '伝票' }).click()
    await page.getByRole('link', { name: '検品する' }).click()
    const foreign = seed.payloads[0].replace(seed.order_number, 'OTHER-ORDER-999')
    await page.getByPlaceholder('QRコードの内容を手入力（CHK1:...）').fill(foreign)
    await page.getByRole('button', { name: '照合する' }).click()
    await expect(page.getByText('別の注文のQRコードです')).toBeVisible()
  })
})
