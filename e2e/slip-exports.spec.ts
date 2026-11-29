import { test, expect, type Page } from '@playwright/test'
import { seed } from './helpers'

// 箱割り番号の行（チェックボックスの aria-label で特定する）
const runRow = (page: Page, id: number) =>
  page.locator('tr', {
    has: page.getByRole('checkbox', { name: `箱割り番号 ${id} を選択` }),
  })

test.describe('伝票出力', () => {
  test('箱割り番号の一覧に伝票数と未出力が表示される', async ({ page }) => {
    await page.goto('/slip_exports')
    await expect(page.getByRole('heading', { name: '伝票出力' })).toBeVisible()

    // seed の箱割り済み注文2件分（4箱の run と 1箱の run）
    expect(seed.packing_runs).toHaveLength(2)
    for (const run of seed.packing_runs) {
      const r = runRow(page, run.id)
      await expect(r).toBeVisible()
      await expect(r.getByText('未出力')).toBeVisible()
      await expect(r.getByRole('cell').nth(2)).toHaveText(String(run.boxes_count))
    }
  })

  test('出力ボタンで伝票出力バッチが開始される', async ({ page }) => {
    await page.goto('/slip_exports')
    const run = seed.packing_runs[0]
    await runRow(page, run.id).getByRole('button', { name: '出力' }).click()

    // バッチ詳細へ遷移し、種別「伝票出力」のバッチが待機中になる
    // （テスト環境ではジョブは external 実行モードのため実行されない）
    await expect(page.getByRole('heading', { name: /バッチ詳細/ })).toBeVisible()
    await expect(page.locator('main').getByText('伝票出力', { exact: true })).toBeVisible()
    await expect(page.getByText('待機中')).toBeVisible()
    await expect(page.getByText(/対象 1 \//)).toBeVisible()
  })
})
