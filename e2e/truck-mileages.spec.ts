import { expect, test } from './fixtures'
import { dateAfter, field, uniqueSuffix } from './helpers'

test.describe('トラック走行距離', () => {
  test('初期走行距離と手動補正を記録し履歴を表示する', async ({ page }) => {
    const vehicleNumber = `ODO${uniqueSuffix()}`

    await page.goto('/trucks')
    await page.getByRole('link', { name: '新規登録' }).click()
    await page.waitForURL('**/trucks/new')
    await field(page, '車両番号').fill(vehicleNumber)
    await field(page, 'ナンバー').fill('品川 500 あ 9876')
    await field(page, '車種').fill('2t')
    await field(page, '積載量').fill('2000')
    await field(page, '所属倉庫').selectOption({ label: 'E2EWH E2Eメイン倉庫' })
    await field(page, '車検期限').fill('2030-12-31')
    await page.getByRole('button', { name: '登録する' }).click()
    await page.waitForURL('**/trucks')

    await page.goto('/truck_mileages')
    await expect(page.getByRole('heading', { name: 'トラック走行距離' })).toBeVisible()
    await field(page, '初期登録するトラック').selectOption({ label: vehicleNumber })
    await field(page, '現在の走行距離（km）').fill('12000')
    await page.getByRole('button', { name: '初期値を登録' }).click()
    await expect(page.getByText('初期値', { exact: true })).toBeVisible()

    await field(page, '操作対象のトラック').selectOption({ label: vehicleNumber })
    await field(page, '対象日').fill(dateAfter(0))
    await field(page, '補正距離（km、増減）').fill('10')
    await field(page, '補正理由').fill('E2E動作確認')
    await page.getByRole('button', { name: '補正を記録' }).click()
    await expect(page.getByText('E2E動作確認')).toBeVisible()
    await expect(page.getByText('12,010')).toBeVisible()
    await page.screenshot({ path: 'docs/manual/images/truck-mileages.png', fullPage: true })
  })
})
