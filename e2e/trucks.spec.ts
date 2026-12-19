import { expect, test } from './fixtures'
import { clickLink, field, row, selectField, uniqueSuffix } from './helpers'

test.describe('トラックマスター', () => {
  test('写真付きで登録・編集し、状態と倉庫で絞り込んで削除できる', async ({ page }) => {
    const vehicleNumber = `TR${uniqueSuffix()}`

    await page.goto('/trucks')
    await clickLink(page.getByRole('link', { name: '新規登録' }), '**/trucks/new')
    await field(page, '車両番号').fill(vehicleNumber)
    await field(page, 'ナンバー').fill('品川 500 あ 1234')
    await field(page, '車種').fill('2t')
    await field(page, '積載量').fill('2000')
    await selectField(page, '所属倉庫').selectOption({ label: 'E2EWH E2Eメイン倉庫' })
    await field(page, '車検期限').fill('2030-12-31')
    await page.locator('main input[type="file"]').setInputFiles('spec/fixtures/files/product.png')
    await page.getByRole('button', { name: '登録する' }).click()
    await expect(row(page, vehicleNumber)).toContainText('稼働中')
    await expect(row(page, vehicleNumber).getByAltText('トラック写真')).toBeVisible()
    await expect(row(page, vehicleNumber).getByRole('button', { name: /に通話$/ })).toBeDisabled()
    await page.screenshot({ path: 'docs/manual/images/truck-calls.png', fullPage: true })

    await row(page, vehicleNumber).getByRole('link', { name: '編集' }).click()
    await expect(field(page, '車両番号')).toHaveAttribute('readonly')
    await selectField(page, '状態').selectOption('maintenance')
    await page.getByRole('button', { name: '更新する' }).click()
    await expect(row(page, vehicleNumber)).toContainText('整備中')

    await selectField(page, '状態').selectOption('maintenance')
    await selectField(page, '所属倉庫').selectOption({ label: 'E2EWH E2Eメイン倉庫' })
    await page.getByRole('button', { name: '検索' }).click()
    await expect(row(page, vehicleNumber)).toBeVisible()

    page.once('dialog', (dialog) => dialog.accept())
    await row(page, vehicleNumber).getByRole('button', { name: '削除' }).click()
    await expect(row(page, vehicleNumber)).toHaveCount(0)
  })
})
