import { test, expect, type Locator, type Page } from '@playwright/test'
import { execSync, spawn, type ChildProcess } from 'node:child_process'
import { closeSync, existsSync, mkdirSync, openSync, readFileSync } from 'node:fs'
import path from 'node:path'
import {
  clickLink,
  fetchOrderBoxes,
  field,
  gotoSlip,
  inspectBox,
  row,
  selectField,
  dateAfter,
} from './helpers'

// バッチが「完了」まで進むことを確認する spec。
// E2E 用サーバーは test 環境（GoodJob は :external）で動くため、通常はジョブが
// 実行されず、他の spec は「バッチが開始される（待機中）」までしか見ていない。
// ここでは beforeAll で GoodJob ワーカー（RAILS_ENV=test）を起動し、
// バッチ詳細画面が「完了」になるまで待つ。通常は Action Cable の配信
// （Redis 経由、CABLE_ADAPTER=redis）で画面が更新されるが、配信を
// 取りこぼしても検知できるよう、再読み込みでの確認も併用する。
// ワーカーのログは tmp/e2e-worker.log に出し、起動確認と失敗時の
// 原因調査に使う。
//
// 干渉対策: 実行順はファイル名順ではなく playwright.config.ts の project
// 依存で明示し、このファイルはワーカーなしの全 spec の後に実行される。
// あわせて beforeAll でワーカー起動前に未実行ジョブを全て破棄するので、
// ワーカーが処理するのはこのファイルで開始したバッチだけになり、
// 他 spec が開始したバッチ・Webhook配送で共有DBの状態は変わらない。
// 他 spec 側もバッチの状態表示を「開始されたこと」だけに緩めてあり、
// ワーカーの稼働状況に依存しない。

// ワーカーのログ出力先（tmp/ は git 管理外）
const WORKER_LOG_PATH = path.join(process.cwd(), 'tmp', 'e2e-worker.log')
// 起動完了の判定に使うログ行（GoodJob がジョブ受付を開始した印）
const WORKER_READY_PATTERN = /Notifier subscribed with LISTEN/
// バッチ完了待ちの上限。負荷次第で完了まで時間がかかることがあるため
// 余裕を持たせる。1テストで2回待つケース（箱割り→伝票出力
// など）があるため、テスト timeout（240秒）に対しても余裕を持たせる
const COMPLETION_TIMEOUT_MS = 90_000

let worker: ChildProcess | undefined
let workerLogFd: number | undefined
let workerSpawnError: Error | undefined

function workerLogTail(lines = 50): string {
  if (!existsSync(WORKER_LOG_PATH)) return '(ワーカーログなし)'
  return readFileSync(WORKER_LOG_PATH, 'utf8').split('\n').slice(-lines).join('\n')
}

// ログに起動完了の印が出るまで条件待ちする。起動前にワーカーが
// 終了したら、ログ末尾を添えて即座に失敗させる（各テストが
// 完了待ちでタイムアウトするまで待たない）
async function waitForWorkerReady(proc: ChildProcess): Promise<void> {
  const deadline = Date.now() + 60_000
  while (Date.now() < deadline) {
    if (workerSpawnError) {
      throw new Error(
        `ワーカーの起動に失敗しました: ${workerSpawnError.message}\n${workerLogTail()}`,
      )
    }
    if (proc.exitCode !== null || proc.signalCode !== null) {
      throw new Error(`ワーカーが起動前に終了しました\n${workerLogTail()}`)
    }
    if (
      existsSync(WORKER_LOG_PATH) &&
      WORKER_READY_PATTERN.test(readFileSync(WORKER_LOG_PATH, 'utf8'))
    ) {
      return
    }
    await new Promise((resolve) => setTimeout(resolve, 500))
  }
  throw new Error(`ワーカーの起動確認がタイムアウトしました\n${workerLogTail()}`)
}

// バッチ完了表示を待つ。通常は画面遷移と Action Cable の配信で
// 完了表示になるため、まず再読み込みなしで待つ（遷移途中の再読み込みは
// 遷移自体を中断してしまう）。配信を取りこぼした可能性がある場合は、
// 画面を再読み込みしてサーバー側の最新状態で確認するフォールバックに
// 切り替える
async function waitForCompletion(page: Page, completed: Locator): Promise<void> {
  const graceMs = 10_000
  const delivered = await expect(completed)
    .toBeVisible({ timeout: graceMs })
    .then(
      () => true,
      () => false,
    )
  if (delivered) return

  try {
    await expect
      .poll(
        async () => {
          if (await completed.isVisible().catch(() => false)) return true
          await page.reload()
          return completed.isVisible().catch(() => false)
        },
        { timeout: COMPLETION_TIMEOUT_MS - graceMs, intervals: [1_000, 2_000, 3_000, 5_000] },
      )
      .toBe(true)
  } catch (error) {
    throw new Error(
      `バッチ完了待ちがタイムアウトしました（${COMPLETION_TIMEOUT_MS / 1_000}秒）: ` +
        `${error instanceof Error ? error.message : String(error)}\n` +
        `--- ワーカーログ末尾 ---\n${workerLogTail()}`,
      { cause: error },
    )
  }
}

test.describe('バッチの完了（ワーカー連動）', () => {
  // 完了待ち最大90秒を2回含むテストがあるため、画面操作分も含めて余裕を持たせる
  test.setTimeout(240_000)

  test.beforeAll(async () => {
    test.setTimeout(120_000)
    // 他 spec がキューに残した未実行ジョブを破棄してからワーカーを起動する
    execSync('bin/rails runner -e test e2e/discard-queued-jobs.rb', {
      cwd: process.cwd(),
      stdio: 'inherit',
    })
    mkdirSync(path.dirname(WORKER_LOG_PATH), { recursive: true })
    workerLogFd = openSync(WORKER_LOG_PATH, 'w')
    workerSpawnError = undefined
    worker = spawn('bundle', ['exec', 'good_job', 'start'], {
      cwd: process.cwd(),
      env: { ...process.env, RAILS_ENV: 'test', CABLE_ADAPTER: 'redis' },
      stdio: ['ignore', workerLogFd, workerLogFd],
    })
    // spawn 自体の失敗（コマンドが無い等）は終了検知では拾えないため記録しておく
    worker.on('error', (error) => {
      workerSpawnError = error
    })
    await waitForWorkerReady(worker)
  })

  test.afterAll(async () => {
    test.setTimeout(60_000)
    if (worker && worker.exitCode === null && worker.signalCode === null) {
      const proc = worker
      const exited = new Promise<void>((resolve) => proc.once('exit', () => resolve()))
      proc.kill('SIGTERM')
      const graceful = await Promise.race([
        exited.then(() => true),
        new Promise<false>((resolve) => setTimeout(() => resolve(false), 15_000)),
      ])
      if (!graceful) {
        proc.kill('SIGKILL')
        await exited
      }
    }
    worker = undefined
    if (workerLogFd !== undefined) {
      closeSync(workerLogFd)
      workerLogFd = undefined
    }
  })

  test('CSV取り込みバッチが完了し、注文が取り込まれる', async ({ page }) => {
    const orderNumber = `E2E-CSV-DONE-${Date.now()}`
    const csv = [
      'order_number,product_code,quantity,recipient_name,recipient_address,recipient_phone,delivery_date',
      `${orderNumber},E2E-001,2,CSV太郎,東京都,090-0000-0000,${dateAfter(15)}`,
      `${orderNumber},E2E-MAIL,1,CSV太郎,東京都,090-0000-0000,${dateAfter(15)}`,
    ].join('\n')
    await page.goto('/orders/import')
    await page.locator('input[type="file"]').setInputFiles({
      name: 'orders.csv',
      mimeType: 'text/csv',
      buffer: Buffer.from(csv),
    })
    await page.getByRole('button', { name: '取り込む' }).click()

    // バッチ詳細画面に遷移する（取り込み画面にも同じ見出しがあるため、
    // 遷移完了はバッチ詳細の見出しで確認する）
    await expect(page.getByRole('heading', { name: /バッチ詳細/ })).toBeVisible()
    await expect(page.getByText('注文CSV取り込み')).toBeVisible()
    await waitForCompletion(page, page.getByText('完了', { exact: true }))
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
    await clickLink(page.getByRole('link', { name: '新規登録' }), '**/orders/new')
    await field(page, '注文番号').fill(orderNumber)
    await selectField(page, '商品').selectOption({ label: 'E2E-002 E2Eサブ商品' })
    await field(page, '個数').fill('3')
    await field(page, '出荷先名').fill('E2E花子')
    await field(page, '出荷先住所').fill('大阪府大阪市1-1-1')
    await field(page, '配送予定日').fill(dateAfter(14))
    await page.getByRole('button', { name: '登録する' }).click()
    await expect(row(page, orderNumber)).toBeVisible()

    await page.goto('/allocations')
    await selectField(page, '引当倉庫').selectOption({ label: 'E2EWH E2Eメイン倉庫' })
    await page.getByRole('checkbox', { name: `${orderNumber} を選択` }).check()
    await page.getByRole('button', { name: /選択した1件を一括引当/ }).click()

    await expect(page.getByText('一括引当', { exact: true })).toBeVisible()
    await waitForCompletion(page, page.getByText('完了', { exact: true }))
    await expect(page.getByText(/対象 1 \/ 成功 1 \/ 失敗 0/)).toBeVisible()

    await page.goto('/allocations')
    await expect(row(page, orderNumber).getByText('引当済')).toBeVisible()
  })

  test('一括箱割りバッチが完了し、伝票出力まで完了する', async ({ page }) => {
    // このテスト専用の注文を作り、個別引当まで進める
    const orderNumber = `E2E-PACK-DONE-${Date.now()}`
    await page.goto('/orders')
    await clickLink(page.getByRole('link', { name: '新規登録' }), '**/orders/new')
    await field(page, '注文番号').fill(orderNumber)
    await selectField(page, '商品').selectOption({ label: 'E2E-001 E2E通常商品' })
    await field(page, '個数').fill('2')
    await field(page, '出荷先名').fill('E2E花子')
    await field(page, '出荷先住所').fill('大阪府大阪市1-1-1')
    await field(page, '配送予定日').fill(dateAfter(14))
    await page.getByRole('button', { name: '登録する' }).click()
    await expect(row(page, orderNumber)).toBeVisible()

    await page.goto('/allocations')
    await selectField(page, '引当倉庫').selectOption({ label: 'E2EWH E2Eメイン倉庫' })
    await row(page, orderNumber).getByRole('button', { name: '引当する' }).click()
    await expect(row(page, orderNumber).getByText('引当済')).toBeVisible()

    // 一括箱割りを開始し、ワーカーで完了するまで待つ
    await page.goto('/packings')
    await page.getByRole('checkbox', { name: `${orderNumber} を選択` }).check()
    await page.getByRole('button', { name: /選択した1件を一括箱割り/ }).click()
    await expect(page.getByText('一括箱割り', { exact: true })).toBeVisible()
    await waitForCompletion(page, page.getByText('完了', { exact: true }))
    await expect(page.getByText(/対象 1 \/ 成功 1 \/ 失敗 0/)).toBeVisible()

    await page.goto('/packings')
    const packed = row(page, orderNumber)
    await expect(packed.getByText('箱割り済').first()).toBeVisible()
    await expect(packed.getByRole('link', { name: /DSP-/ }).first()).toBeVisible()

    // 伝票出力もワーカーで完了させ、一覧で出力済になることを確認する
    const { packing_run_id } = fetchOrderBoxes(orderNumber)
    await page.goto('/slip_exports')
    const runRow = page.locator('tr', {
      has: page.getByRole('checkbox', { name: `箱割り番号 ${packing_run_id} を選択` }),
    })
    await runRow.getByRole('button', { name: '出力' }).click()
    await expect(page.getByRole('heading', { name: /バッチ詳細/ })).toBeVisible()
    await expect(page.locator('main').getByText('伝票出力', { exact: true })).toBeVisible()
    await waitForCompletion(page, page.getByText('完了', { exact: true }))
    await expect(page.getByText(/対象 1 \/ 成功 1 \/ 失敗 0/)).toBeVisible()

    await page.goto('/slip_exports')
    // 出力済みの run は選択チェックボックスが描画されないため、番号のセルで特定する
    const exportedRow = page.locator('tr', {
      has: page.getByRole('cell', { name: String(packing_run_id), exact: true }),
    })
    await expect(exportedRow.getByText('出力済')).toBeVisible()
  })

  test('一括出庫バッチが完了し、注文が出荷済になる', async ({ page }) => {
    // このテスト専用の注文を作り、引当・箱割り・検品まで進める
    const orderNumber = `E2E-SHIP-DONE-${Date.now()}`
    await page.goto('/orders')
    await clickLink(page.getByRole('link', { name: '新規登録' }), '**/orders/new')
    await field(page, '注文番号').fill(orderNumber)
    await selectField(page, '商品').selectOption({ label: 'E2E-001 E2E通常商品' })
    await field(page, '個数').fill('2')
    await field(page, '出荷先名').fill('E2E花子')
    await field(page, '出荷先住所').fill('大阪府大阪市1-1-1')
    await field(page, '配送予定日').fill(dateAfter(14))
    await page.getByRole('button', { name: '登録する' }).click()
    await expect(row(page, orderNumber)).toBeVisible()

    await page.goto('/allocations')
    await selectField(page, '引当倉庫').selectOption({ label: 'E2EWH E2Eメイン倉庫' })
    await row(page, orderNumber).getByRole('button', { name: '引当する' }).click()
    await expect(row(page, orderNumber).getByText('引当済')).toBeVisible()

    await page.goto('/packings')
    await row(page, orderNumber).getByRole('button', { name: '箱割りする' }).click()
    await expect(row(page, orderNumber).getByText('箱割り済').first()).toBeVisible()

    const { boxes } = fetchOrderBoxes(orderNumber)
    await gotoSlip(page, boxes[0].slip_number)
    await inspectBox(page, boxes[0])

    // 検品済みの箱を選んで一括出庫を開始し、ワーカーで完了するまで待つ
    await page.goto('/shipments')
    await page.getByRole('checkbox', { name: `${boxes[0].slip_number} を選択` }).check()
    await page.getByRole('button', { name: /選択した1件を一括出庫/ }).click()
    await expect(page.getByText('一括出庫', { exact: true })).toBeVisible()
    await waitForCompletion(page, page.getByText('完了', { exact: true }))
    await expect(page.getByText(/対象 1 \/ 成功 1 \/ 失敗 0/)).toBeVisible()

    await page.goto('/orders')
    await expect(row(page, orderNumber).getByText('出荷済')).toBeVisible()
  })

  test('同一出荷先の2注文を一括箱割りすると1つの箱に同梱される', async ({ page }) => {
    // 同一出荷先（宛名・住所・配送予定日が同じ）の注文を2件作る
    const suffix = Date.now()
    const orderNumbers = [`E2E-CONS-A-${suffix}`, `E2E-CONS-B-${suffix}`]
    for (const orderNumber of orderNumbers) {
      await page.goto('/orders')
      await clickLink(page.getByRole('link', { name: '新規登録' }), '**/orders/new')
      await field(page, '注文番号').fill(orderNumber)
      await selectField(page, '商品').selectOption({ label: 'E2E-001 E2E通常商品' })
      await field(page, '個数').fill('2')
      await field(page, '出荷先名').fill('E2E同梱太郎')
      await field(page, '出荷先住所').fill('東京都千代田区9-9-9')
      await field(page, '配送予定日').fill(dateAfter(14))
      await page.getByRole('button', { name: '登録する' }).click()
      await expect(row(page, orderNumber)).toBeVisible()
    }

    // 同じ倉庫から引当されるよう、2件まとめて一括引当する
    await page.goto('/allocations')
    await selectField(page, '引当倉庫').selectOption({ label: 'E2EWH E2Eメイン倉庫' })
    for (const orderNumber of orderNumbers) {
      await page.getByRole('checkbox', { name: `${orderNumber} を選択` }).check()
    }
    await page.getByRole('button', { name: /選択した2件を一括引当/ }).click()
    await expect(page.getByText('一括引当', { exact: true })).toBeVisible()
    await waitForCompletion(page, page.getByText('完了', { exact: true }))
    await expect(page.getByText(/対象 2 \/ 成功 2 \/ 失敗 0/)).toBeVisible()

    // 2件を選んで一括箱割りし、ワーカーで完了するまで待つ
    await page.goto('/packings')
    for (const orderNumber of orderNumbers) {
      await page.getByRole('checkbox', { name: `${orderNumber} を選択` }).check()
    }
    await page.getByRole('button', { name: /選択した2件を一括箱割り/ }).click()
    await expect(page.getByText('一括箱割り', { exact: true })).toBeVisible()
    await waitForCompletion(page, page.getByText('完了', { exact: true }))
    await expect(page.getByText(/対象 2 \/ 成功 2 \/ 失敗 0/)).toBeVisible()

    // 両注文とも箱割り済で、同じ伝票に同梱バッジが付く
    await page.goto('/packings')
    const slipNumbers: string[] = []
    for (const orderNumber of orderNumbers) {
      // 同梱バッジにも相手の注文番号が入るため、注文番号セルで正確に行を特定する
      const packed = page.locator('tr', {
        has: page.getByRole('cell', { name: orderNumber, exact: true }),
      })
      await expect(packed.getByText('箱割り済').first()).toBeVisible()
      await expect(packed.getByText(`同梱: ${orderNumbers[0]}、${orderNumbers[1]}`)).toBeVisible()
      const slipLink = packed.getByRole('link', { name: /DSP-/ }).first()
      slipNumbers.push((await slipLink.textContent())!.trim())
    }
    expect(slipNumbers[0]).toBe(slipNumbers[1])
  })

  test('欠品シミュレーションを手動実行すると結果画面に判定が表示される', async ({ page }) => {
    await page.goto('/shortage_simulations')
    await expect(page.getByRole('heading', { name: '欠品シミュレーション' })).toBeVisible()
    await page.getByRole('button', { name: '今すぐ実行' }).click()

    // ワーカーでバッチが完了すると配信を受けて結果が表示される
    await waitForCompletion(page, page.getByText(/対象 \d+件：引当可能 \d+件/))
    await expect(page.getByRole('columnheader', { name: '判定' })).toBeVisible()
  })
})
