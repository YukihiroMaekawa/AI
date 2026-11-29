import { test, expect } from '@playwright/test'
import { spawn, type ChildProcess } from 'node:child_process'
import { field, row, selectField } from './helpers'

// バッチが「完了」まで進むことを確認する spec。
// E2E 用サーバーは test 環境（GoodJob は :external）で動くため、通常はジョブが
// 実行されず、他の spec は「バッチが開始される（待機中）」までしか見ていない。
// ここでは beforeAll で GoodJob ワーカー（RAILS_ENV=test）を起動し、
// バッチ詳細画面が「完了」になるまでポーリングする。
//
// 干渉対策: このファイルはファイル名順で全 spec の最後に実行される。
// ワーカーはこのファイルの実行中だけ動くので、他の spec が開始したバッチは
// 待機中のまま残り、既存のアサーション（待機中・処理中の表示）は壊れない。
// ワーカーがキューに残っていた他 spec のジョブを処理しても、後に実行される
// spec はないため、状態変更の影響を受けるテストはない。

let worker: ChildProcess | undefined

test.describe('バッチの完了（ワーカー連動）', () => {
  test.setTimeout(120_000)

  test.beforeAll(async () => {
    worker = spawn('bundle', ['exec', 'good_job', 'start'], {
      cwd: process.cwd(),
      env: { ...process.env, RAILS_ENV: 'test' },
      stdio: ['ignore', 'pipe', 'pipe'],
    })
    // パイプを読み捨ててワーカーがログで詰まらないようにする
    worker.stdout?.on('data', () => {})
    worker.stderr?.on('data', () => {})
    // 起動（Rails の読み込み）待ちとして少し待つ。
    // 実際の同期は各テストの完了ポーリング（最大60秒）で取る
    await new Promise<void>((resolve) => {
      const timer = setTimeout(resolve, 5_000)
      worker?.on('error', () => {
        clearTimeout(timer)
        resolve()
      })
    })
  })

  test.afterAll(async () => {
    worker?.kill('SIGTERM')
    await new Promise((resolve) => setTimeout(resolve, 1_000))
    worker?.kill('SIGKILL')
    worker = undefined
  })

  test('CSV取り込みバッチが完了し、注文が取り込まれる', async ({ page }) => {
    const orderNumber = `E2E-CSV-DONE-${Date.now()}`
    const csv = [
      'order_number,product_code,quantity,recipient_name,recipient_address,recipient_phone,delivery_date,status',
      `${orderNumber},E2E-001,2,CSV太郎,東京都,090-0000-0000,2026-12-27,pending`,
      `${orderNumber},E2E-MAIL,1,CSV太郎,東京都,090-0000-0000,2026-12-27,pending`,
    ].join('\n')
    await page.goto('/orders/import')
    await page.locator('input[type="file"]').setInputFiles({
      name: 'orders.csv',
      mimeType: 'text/csv',
      buffer: Buffer.from(csv),
    })
    await page.getByRole('button', { name: '取り込む' }).click()

    // バッチ詳細画面に遷移する。処理中は3秒ごとに自動更新されるので完了まで待てる
    await expect(page.getByText('注文CSV取り込み')).toBeVisible()
    await expect(page.getByText('完了', { exact: true })).toBeVisible({ timeout: 60_000 })
    // 対象はCSVの行数（2行）、成功は取り込めた注文件数（同じ注文番号の2行で1件）
    await expect(page.getByText(/対象 2 \/ 成功 1 \/ 失敗 0/)).toBeVisible()

    // 取り込まれた注文が未出荷で存在する
    await page.goto('/orders')
    await expect(row(page, orderNumber).getByText('未出荷')).toBeVisible()
  })

  test('一括引当バッチが完了し、注文が引当済になる', async ({ page }) => {
    // このテスト専用の未出荷注文を作る
    const orderNumber = `E2E-BULK-DONE-${Date.now()}`
    await page.goto('/orders')
    await page.getByRole('link', { name: '新規登録' }).click()
    await field(page, '注文番号').fill(orderNumber)
    await selectField(page, '商品').selectOption({ label: 'E2E-002 E2Eサブ商品' })
    await field(page, '個数').fill('3')
    await field(page, '出荷先名').fill('E2E花子')
    await field(page, '出荷先住所').fill('大阪府大阪市1-1-1')
    await field(page, '配送予定日').fill('2026-12-26')
    await page.getByRole('button', { name: '登録する' }).click()
    await expect(row(page, orderNumber)).toBeVisible()

    await page.goto('/allocations')
    await selectField(page, '引当倉庫').selectOption({ label: 'E2EWH E2Eメイン倉庫' })
    await page.getByRole('checkbox', { name: `${orderNumber} を選択` }).check()
    await page.getByRole('button', { name: /選択した1件を一括引当/ }).click()

    await expect(page.getByText('一括引当', { exact: true })).toBeVisible()
    await expect(page.getByText('完了', { exact: true })).toBeVisible({ timeout: 60_000 })
    await expect(page.getByText(/対象 1 \/ 成功 1 \/ 失敗 0/)).toBeVisible()

    await page.goto('/allocations')
    await expect(row(page, orderNumber).getByText('引当済')).toBeVisible()
  })
})
