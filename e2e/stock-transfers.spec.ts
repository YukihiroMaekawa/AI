import { test, expect } from '@playwright/test'
import {
  acceptDialogs,
  clickLink,
  field,
  row,
  selectField,
  createProduct,
  uniqueSuffix,
} from './helpers'

// 在庫移動: 棚の在庫を別の倉庫の棚へ移す E2E。
// 在庫の増減を確実に追えるよう、このテスト専用の商品を作ってから移動する。
test.describe('在庫移動', () => {
  test('棚の在庫を別の倉庫の棚へ一部移動できる', async ({ page }) => {
    acceptDialogs(page)
    const suffix = uniqueSuffix()
    const productCode = `E2E-TR-P-${Date.now()}`
    const productName = `E2E移動テスト商品${suffix}`

    // 専用商品を作る
    await createProduct(page, productCode, productName)

    // 移動元の在庫を登録する（メイン倉庫の棚001に10個）
    await page.goto('/stocks')
    await clickLink(page.getByRole('link', { name: '在庫登録' }), '**/stocks/new')
    await selectField(page, '商品').selectOption({ label: `${productCode} ${productName}` })
    await page
      .getByLabel('棚', { exact: true })
      .selectOption({ label: 'E2EL E2E第1ロケーション / 棚001' })
    await field(page, '数量').fill('10')
    await page.getByRole('button', { name: '登録する' }).click()
    await expect(page.getByText(productName)).toBeVisible()

    // 在庫一覧の行から移動画面へ進む（移動元は選択済みで、移動可能量が表示される）
    await page.goto(`/stocks?code=${productCode}`)
    const sourceRow = row(page, '棚001')
    await expect(sourceRow).toContainText('10 個')
    await clickLink(sourceRow.getByRole('link', { name: '移動' }), /\/stock_transfers\/new/)
    await expect(page.getByText('移動可能 10')).toBeVisible()

    // 移動先にサブ倉庫の棚001を選び、4個を移動する。
    // 選択のたびにサーバーへ再取得し、選択状態は props で受け取る。
    // 選択肢の表示（E2EL2・棚001）は再取得前から満たされうるため、
    // 表示待ちでは完了を待てない。完了前に次の選択をすると古い props を
    // 基に再取得して上位の選択が巻き戻ったり、移動先未選択のまま
    // 送信されたりする。URLに選択IDが付くまで待つ
    await Promise.all([
      page.waitForURL(/[?&]destination_warehouse_id=\d+/),
      selectField(page, '移動先の倉庫').selectOption({ label: 'E2ESUB E2Eサブ倉庫' }),
    ])
    await Promise.all([
      page.waitForURL(/[?&]destination_location_id=\d+/),
      selectField(page, '移動先のロケーション').selectOption({
        label: 'E2EL2 E2Eサブロケーション',
      }),
    ])
    await Promise.all([
      page.waitForURL(/[?&]destination_shelf_id=\d+/),
      selectField(page, '移動先の棚').selectOption({
        label: 'E2EL2 E2Eサブロケーション / 棚001',
      }),
    ])
    await field(page, '移動数量').fill('4')
    await page.getByRole('button', { name: '移動する' }).click()
    // 送信（Inertia の非同期POST）が完了して在庫一覧へ戻るまで待つ。
    // 待たずに goto すると送信リクエストが中断され、移動が実行されない
    await page.waitForURL('**/stocks')

    // 在庫一覧で、移動元が6個・移動先（サブ倉庫）が4個になっている
    await page.goto(`/stocks?code=${productCode}`)
    await expect(page.getByText('6 個')).toBeVisible()
    await expect(page.getByText('4 個')).toBeVisible()
  })
})
