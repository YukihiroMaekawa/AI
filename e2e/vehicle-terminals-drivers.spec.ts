import { expect, test } from './fixtures'
import { clickLink, field, row, selectField, uniqueSuffix } from './helpers'

test.describe('車両端末・ドライバーマスター', () => {
  test('ドライバーと車両端末を登録・編集・削除できる', async ({ page }) => {
    const suffix = uniqueSuffix()
    const driverCode = `DRV-${suffix}`
    const vehicleNumber = `TR-${suffix}`
    const terminalCode = `TERM-${suffix}`

    await page.goto('/drivers')
    await clickLink(page.getByRole('link', { name: '新規登録' }), '**/drivers/new')
    await field(page, 'ドライバーID').fill(driverCode)
    await field(page, '氏名').fill('E2Eドライバー')
    await field(page, '電話番号').fill('090-1234-5678')
    await page.getByRole('button', { name: '登録する' }).click()
    await expect(row(page, driverCode)).toContainText('E2Eドライバー')

    await row(page, driverCode).getByRole('link', { name: '編集' }).click()
    await expect(field(page, 'ドライバーID')).toHaveAttribute('readonly')
    await field(page, '氏名').fill('E2Eドライバー更新')
    await page.getByRole('button', { name: '更新する' }).click()
    await expect(row(page, driverCode)).toContainText('E2Eドライバー更新')

    await page.goto('/trucks')
    await clickLink(page.getByRole('link', { name: '新規登録' }), '**/trucks/new')
    await field(page, '車両番号').fill(vehicleNumber)
    await field(page, 'ナンバー').fill('品川 500 あ 2345')
    await field(page, '車種').fill('2t')
    await field(page, '積載量').fill('2000')
    await selectField(page, '所属倉庫').selectOption({ label: 'E2EWH E2Eメイン倉庫' })
    await field(page, '車検期限').fill('2030-12-31')
    await page.getByRole('button', { name: '登録する' }).click()
    await expect(row(page, vehicleNumber)).toBeVisible()

    await page.goto('/vehicle_terminals')
    await clickLink(page.getByRole('link', { name: '新規登録' }), '**/vehicle_terminals/new')
    await field(page, '端末ID').fill(terminalCode)
    await selectField(page, '紐付けるトラック').selectOption({ label: `トラック ${vehicleNumber}` })
    await field(page, '6桁パスワード').fill('123456')
    await page.getByRole('button', { name: '登録する' }).click()
    await expect(row(page, terminalCode)).toContainText(vehicleNumber)

    await row(page, terminalCode).getByRole('link', { name: '編集' }).click()
    await expect(field(page, '端末ID')).toHaveAttribute('readonly')
    await field(page, '6桁パスワード').fill('654321')
    await page.getByRole('button', { name: '更新する' }).click()
    await expect(row(page, terminalCode)).toBeVisible()

    page.once('dialog', (dialog) => dialog.accept())
    await row(page, terminalCode).getByRole('button', { name: '削除' }).click()
    await expect(row(page, terminalCode)).toHaveCount(0)

    await page.goto('/trucks')
    page.once('dialog', (dialog) => dialog.accept())
    await row(page, vehicleNumber).getByRole('button', { name: '削除' }).click()
    await expect(row(page, vehicleNumber)).toHaveCount(0)

    await page.goto('/drivers')
    page.once('dialog', (dialog) => dialog.accept())
    await row(page, driverCode).getByRole('button', { name: '削除' }).click()
    await expect(row(page, driverCode)).toHaveCount(0)
  })
})
