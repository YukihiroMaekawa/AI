import { expect, test } from './fixtures'
import { clickLink, field, row, selectField, uniqueSuffix } from './helpers'

test.describe('運行管理', () => {
  test('トラックの状態一覧と軌跡検索画面を表示する', async ({ page }) => {
    const vehicleNumber = `OPS${uniqueSuffix()}`

    await page.goto('/trucks')
    await clickLink(page.getByRole('link', { name: '新規登録' }), '**/trucks/new')
    await field(page, '車両番号').fill(vehicleNumber)
    await field(page, 'ナンバー').fill('品川 500 あ 9876')
    await field(page, '車種').fill('2t')
    await field(page, '積載量').fill('2000')
    await selectField(page, '所属倉庫').selectOption({ label: 'E2EWH E2Eメイン倉庫' })
    await field(page, '車検期限').fill('2030-12-31')
    await page.getByRole('button', { name: '登録する' }).click()
    await page.waitForURL('**/trucks')

    await page.goto('/truck_tracking')
    await expect(page.getByRole('heading', { name: '運行管理' })).toBeVisible()
    await expect(row(page, vehicleNumber)).toContainText('未ログイン')
    await expect(row(page, vehicleNumber)).toContainText('E2EWH E2Eメイン倉庫')
    await expect(field(page, '軌跡を表示するトラック')).toBeVisible()
    await selectField(page, '軌跡を表示するトラック').selectOption({
      label: `${vehicleNumber} / E2EWH E2Eメイン倉庫`,
    })
    await field(page, '開始日時').fill('2026-12-19T08:00')
    await field(page, '終了日時').fill('2026-12-19T09:00')
    await Promise.all([
      page.waitForURL(/[?&]truck_id=\d+/),
      page.getByRole('button', { name: '軌跡を検索' }).click(),
    ])
    await page.screenshot({ path: 'docs/manual/images/truck-tracking.png', fullPage: true })
  })
})
