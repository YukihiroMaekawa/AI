import { test, expect } from '@playwright/test'
import { acceptDialogs, field, row, selectField } from './helpers'

// 在庫移動: 棚の在庫を別の倉庫の棚へ移す E2E。
// 在庫の増減を確実に追えるよう、このテスト専用の商品を作ってから移動する。
test.describe('在庫移動', () => {
  test('棚の在庫を別の倉庫の棚へ一部移動できる', async ({ page }) => {
    acceptDialogs(page)
    const suffix = Date.now() % 100000
    const productCode = `E2E-TR-P-${Date.now()}`
    const productName = `E2E移動テスト商品${suffix}`

    // 専用商品を作る
    await page.goto('/products')
    await page.getByRole('link', { name: '新規登録' }).click()
    await field(page, '商品コード').fill(productCode)
    await field(page, '商品名').fill(productName)
    await field(page, 'カテゴリ').fill('食品')
    await field(page, '重量（g）').fill('300')
    // 遷移直後の最初の入力はフォームの状態に反映されないことがあるため入れ直す
    await field(page, '商品コード').fill(productCode)
    await page.getByRole('button', { name: '登録する' }).click()
    await expect(row(page, productCode)).toBeVisible()

    // 移動元の在庫を登録する（メイン倉庫の棚001に10個）
    await page.goto('/stocks')
    await page.getByRole('link', { name: '在庫登録' }).click()
    await selectField(page, '商品').selectOption({ label: `${productCode} ${productName}` })
    await page
      .getByLabel('棚', { exact: true })
      .selectOption({ label: 'E2EL E2E第1ロケーション / 棚001' })
    await field(page, '数量').fill('10')
    // 遷移直後の最初の入力はフォームの状態に反映されないことがあるため入れ直す
    await field(page, '数量').fill('10')
    await page.getByRole('button', { name: '登録する' }).click()
    await expect(page.getByText(productName)).toBeVisible()

    // 在庫一覧の行から移動画面へ進む（移動元は選択済みで、移動可能量が表示される）
    await page.goto(`/stocks?code=${productCode}`)
    const sourceRow = row(page, '棚001')
    await expect(sourceRow).toContainText('10 個')
    await sourceRow.getByRole('link', { name: '移動' }).click()
    await expect(page.getByRole('link', { name: '在庫移動' })).toBeVisible()
    await expect(page.getByText('移動可能 10')).toBeVisible()

    // 移動先にサブ倉庫の棚001を選び、4個を移動する
    await selectField(page, '移動先の倉庫').selectOption({ label: 'E2ESUB E2Eサブ倉庫' })
    await expect(selectField(page, '移動先のロケーション')).toContainText('E2EL2')
    await selectField(page, '移動先のロケーション').selectOption({
      label: 'E2EL2 E2Eサブロケーション',
    })
    await expect(selectField(page, '移動先の棚')).toContainText('棚001')
    await selectField(page, '移動先の棚').selectOption({
      label: 'E2EL2 E2Eサブロケーション / 棚001',
    })
    await field(page, '移動数量').fill('4')
    // 遷移直後の最初の入力はフォームの状態に反映されないことがあるため入れ直す
    await field(page, '移動数量').fill('4')
    await page.getByRole('button', { name: '移動する' }).click()

    // 在庫一覧で、移動元が6個・移動先（サブ倉庫）が4個になっている
    await page.goto(`/stocks?code=${productCode}`)
    await expect(page.getByText('6 個')).toBeVisible()
    await expect(page.getByText('4 個')).toBeVisible()
  })
})
