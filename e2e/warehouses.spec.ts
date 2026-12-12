import { test, expect } from '@playwright/test'
import { clickLink, field, row, selectField, uniqueSuffix } from './helpers'

test.describe('倉庫・ロケーション・棚マスター', () => {
  test('倉庫一覧にシード倉庫が表示され、新規登録できる', async ({ page }) => {
    const code = `E2EW${uniqueSuffix()}`
    await page.goto('/warehouses')
    await expect(row(page, 'E2EWH')).toContainText('E2Eメイン倉庫')
    await expect(row(page, 'E2ESUB')).toContainText('E2Eサブ倉庫')

    await clickLink(page.getByRole('link', { name: '新規登録' }), '**/warehouses/new')
    await field(page, '倉庫コード').fill(code)
    await field(page, '名称').fill('E2E追加倉庫')
    await page.getByRole('button', { name: '登録する' }).click()
    await expect(row(page, code)).toContainText('E2E追加倉庫')
  })

  test('ロケーションを登録できる', async ({ page }) => {
    const code = `E2L${uniqueSuffix()}`
    await page.goto('/locations')
    await expect(row(page, 'E2E第1ロケーション')).toContainText('E2EL')

    await clickLink(page.getByRole('link', { name: '新規登録' }), '**/locations/new')
    await selectField(page, '倉庫').selectOption({ label: 'E2EWH E2Eメイン倉庫' })
    await field(page, 'ロケーションコード').fill(code)
    await field(page, '名称').fill('E2E追加ロケーション')
    await page.getByRole('button', { name: '登録する' }).click()
    await expect(row(page, code)).toContainText('E2E追加ロケーション')
  })

  test('棚を登録できる', async ({ page }) => {
    const code = `E${Date.now() % 10000}`
    await page.goto('/shelves')
    await expect(row(page, 'E2E第1ロケーション').first()).toBeVisible()

    await clickLink(page.getByRole('link', { name: '新規登録' }), '**/shelves/new')
    await selectField(page, 'ロケーション').selectOption({ label: 'E2EL E2E第1ロケーション' })
    await field(page, '棚コード').fill(code)
    await page.getByRole('button', { name: '登録する' }).click()
    await expect(row(page, code)).toBeVisible()
  })

  test('棚QRラベル画面に棚ごとのQRラベルが表示される', async ({ page }) => {
    await page.goto('/shelves/qr_labels')
    await expect(page.getByRole('heading', { name: '棚QRラベル' })).toBeVisible()
    // シード棚3件分: 倉庫・ロケーション・棚コードとQRペイロードが表示される
    await expect(page.getByText('E2EL E2E第1ロケーション / 棚001')).toBeVisible()
    await expect(page.getByText('E2EL E2E第1ロケーション / 棚002')).toBeVisible()
    await expect(page.getByText('E2EL2 E2Eサブロケーション / 棚001')).toBeVisible()
    await expect(page.getByText('E2EWH E2Eメイン倉庫').first()).toBeVisible()
    await expect(page.getByText('E2ESUB E2Eサブ倉庫')).toBeVisible()
    await expect(page.getByText('SHELF1:E2EWH:E2EL:001')).toBeVisible()
    await expect(page.getByText('SHELF1:E2EWH:E2EL:002')).toBeVisible()
    await expect(page.getByText('SHELF1:E2ESUB:E2EL2:001')).toBeVisible()
  })
})
