import { test, expect } from './fixtures'
import { clickLink, field, row } from './helpers'

test('エリアを登録して倉庫に配送可能エリアを設定できる', async ({ page }) => {
  const areaName = 'E2E配送エリア'
  await page.goto('/areas')

  await clickLink(page.getByRole('link', { name: '新規登録' }), '**/areas/new')
  await field(page, 'エリア名').fill(areaName)
  await field(page, '都道府県').nth(0).fill('東京都')
  await field(page, '市区町村（任意）').nth(0).fill('足立区')
  await page.getByRole('button', { name: '配送先を追加' }).click()
  await field(page, '都道府県').nth(1).fill('埼玉県')
  await page.getByRole('button', { name: '登録する' }).click()
  await page.waitForURL('**/areas')

  await expect(row(page, areaName)).toContainText('東京都足立区')
  await expect(row(page, areaName)).toContainText('埼玉県')
  await page.screenshot({ path: 'docs/manual/images/area-master.png', fullPage: true })

  await page.goto('/warehouses')
  await clickLink(row(page, 'E2EWH').getByRole('link', { name: '編集' }), '**/warehouses/*/edit')
  await page.getByRole('combobox', { name: '配送可能エリア' }).press('ArrowDown')
  await page.getByRole('combobox', { name: '配送可能エリア' }).press('Enter')
  await page.getByRole('combobox', { name: '配送可能エリア' }).press('Escape')
  await page.getByRole('button', { name: '更新する' }).click()
  await page.waitForURL('**/warehouses')
  await expect(row(page, 'E2EWH')).toContainText(areaName)
})
