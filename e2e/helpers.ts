import { expect, type Locator, type Page } from '@playwright/test'
import { execSync } from 'node:child_process'
import fs from 'node:fs'
import path from 'node:path'

export type SeedBox = {
  slip_number: string
  delivery_type: 'normal' | 'mail' | 'cool'
  payloads: string[]
  shelf_payloads: string[]
}

export type SeedPackingRun = {
  id: number
  boxes_count: number
  orders_count: number
}

export type SeedData = {
  customer_delivery_tracking: {
    order_number: string
  }
  dispatch: {
    delivery_date: string
    slip_number: string
    order_id: number
    order_number: string
  }
  orders: {
    pending: string
    pending_bulk: string
    insufficient: string
    allocated: string
    insertion: string
    packed: string
    packed_inspection: string
  }
  boxes: Record<string, SeedBox[]>
  packing_runs: SeedPackingRun[]
}

// seed.rb が書き出す初期データ（注文番号・伝票番号・検品用QRペイロード）。
// .seed.json は生成物で git 管理しないため、ファイルが無い状態で spec が
// 読み込まれても落ちないよう、アクセスのたびに読み直す遅延評価にする
// （globalSetup の seed 実行後に読まれる）
export const seed = new Proxy({} as SeedData, {
  get: (_target, prop) =>
    (
      JSON.parse(
        fs.readFileSync(path.resolve(process.cwd(), 'e2e/.seed.json'), 'utf-8'),
      ) as SeedData
    )[prop as keyof SeedData],
})

// テストデータのコード・名称に付ける一意な接尾辞。
// Date.now() % 100000 は100秒周期で衝突するため、時刻＋乱数で作る
export function uniqueSuffix(): string {
  return `${Date.now().toString(36)}${Math.floor(Math.random() * 36 ** 4)
    .toString(36)
    .padStart(4, '0')}`.toUpperCase()
}

// 今日から指定日数後の日付（YYYY-MM-DD）。配送予定日・入庫予定日・賞味期限など
// 「未来の日付」が前提の入力に使う。固定日付だと、その日を過ぎた時点で
// 全注文が遅延扱いになるなど表示前提が静かに変わってしまうため
export function dateAfter(days: number): string {
  // サーバー（Asia/Tokyo）の「今日」とずれないよう、東京の日付を基準にする。
  // 実行環境のタイムゾーン基準だと、深夜帯に1日ずれて期限表示などが食い違う
  const tokyoToday = new Intl.DateTimeFormat('en-CA', { timeZone: 'Asia/Tokyo' }).format(new Date())
  const date = new Date(`${tokyoToday}T00:00:00Z`)
  date.setUTCDate(date.getUTCDate() + days)
  return [
    date.getUTCFullYear(),
    String(date.getUTCMonth() + 1).padStart(2, '0'),
    String(date.getUTCDate()).padStart(2, '0'),
  ].join('-')
}

// 画面操作で作った注文の箱情報と箱割り番号を、テスト用DBから取得する。
// 検品の手入力フォールバックに必要な QR ペイロードは、QR を実際に読み取る
// 代わりに seed.rb と同じ経路（rails runner）で得る。
export function fetchOrderBoxes(orderNumber: string): {
  packing_run_id: number
  boxes: SeedBox[]
} {
  const out = execSync(`bin/rails runner -e test e2e/payloads.rb ${orderNumber}`, {
    cwd: process.cwd(),
    encoding: 'utf-8',
  })
  const lastLine = out.trim().split('\n').at(-1)!
  return JSON.parse(lastLine) as { packing_run_id: number; boxes: SeedBox[] }
}

// フォーム入力欄はラベル文言で引く（Mantine の label は htmlFor で
// 入力欄に関連付けられている）。探索範囲は main 内に限定する。レイアウト側
// （サイドバーの「ロケーション」等）に同じ文言があると、そちらを掴んで
// しまうため。exact 指定で「商品」と「商品コード」のような部分一致の
// 取り違えを防ぐ（必須マーク等の付加表示は許容される）
export const field = (page: Page, label: string) =>
  page.locator('main').getByLabel(label, { exact: true })

export const selectField = (page: Page, label: string) =>
  page.locator('main').getByLabel(label, { exact: true })

// 引当一覧で倉庫を選ぶ。倉庫の変更は preserveState: false の再取得で、
// 完了すると選択チェックがリセットされ、引当ボタンの送信先倉庫も
// 差し替わる。完了前にチェックや引当ボタンを操作すると、チェックが
// 消えて一括引当ボタンが「選択したN件」にならなかったり、古い倉庫で
// 引当されたりする（CIで実際に発生）。URLに warehouse_id が付くまで待つ
export async function selectAllocationWarehouse(page: Page) {
  await Promise.all([
    page.waitForURL(/[?&]warehouse_id=\d+/),
    selectField(page, '引当倉庫').selectOption({ label: 'E2EWH E2Eメイン倉庫' }),
  ])
}

// リンクをクリックし、Inertia の遷移が完了して URL が遷移先に変わるまで待つ。
// Inertia の画面遷移は非同期（ページ情報の取得とコンポーネントの読み込み後に
// 画面が差し替わる）ため、クリック直後にフォーム操作をすると、差し替え前の
// 一覧画面にある同名の検索欄・絞り込みへ入力されたり、絞り込みの再検索が
// 遷移を取り消したりする。URL の変化が遷移完了の合図になる
export async function clickLink(locator: Locator, url: string | RegExp) {
  await locator.click()
  await locator.page().waitForURL(url)
}

// テーブルの行（テキストを含む行）
export const row = (page: Page, text: string) => page.locator('tr', { hasText: text })

// 一覧画面を絞り込み条件付きで開く。一覧は20件ページネーションのため、
// 無条件で開くと作った行が2ページ目以降に押し出されて見えなくなる。
// 特定の行を確認するときは、検索パラメータで絞ってから開く
export async function gotoList(page: Page, path: string, params: Record<string, string> = {}) {
  const query = new URLSearchParams(params).toString()
  await page.goto(query ? `${path}?${query}` : path)
}

// テスト専用の商品（特性1件）を画面から登録し、商品コードで絞った一覧で表示を確認する。
// 商品登録そのものが検証対象のspec（products.spec.ts）では使わない
export async function createProduct(
  page: Page,
  code: string,
  name: string,
  options: {
    category?: string
    weight?: string
    lowStockThreshold?: string
    price?: string
    taxRate?: string
  } = {},
) {
  await page.goto('/products')
  await clickLink(page.getByRole('link', { name: '新規登録' }), '**/products/new')
  await field(page, '商品コード').fill(code)
  await field(page, '商品名').fill(name)
  await field(page, '販売用商品CD').fill(code)
  await field(page, 'SKU').fill(code)
  await field(page, 'カテゴリ').fill(options.category ?? '食品')
  await field(page, '重量（g）').fill(options.weight ?? '300')
  if (options.lowStockThreshold !== undefined) {
    await field(page, '在庫下限数').fill(options.lowStockThreshold)
  }
  if (options.price !== undefined) {
    await field(page, '販売金額（税抜・円）').fill(options.price)
  }
  if (options.taxRate !== undefined) {
    await selectField(page, '消費税率').selectOption({ label: options.taxRate })
  }
  await page.getByRole('button', { name: '登録する' }).click()
  // 登録のPOST完了（一覧への遷移）を待ってから絞り込み直す。
  // 待たずに goto すると送信が中断され、登録が実行されないことがある
  await page.waitForURL('**/products')
  await gotoList(page, '/products', { code })
  await expect(row(page, code)).toBeVisible()
}

// テスト専用の注文（1明細）を画面から登録し、注文番号で絞った一覧で
// 表示を確認する。注文登録そのものが検証対象のspecでは使わない
export async function createOrder(
  page: Page,
  orderNumber: string,
  options: {
    productLabel?: string
    quantity?: string
    recipientName?: string
    recipientAddress?: string
    deliveryDays?: number
  } = {},
) {
  await page.goto('/orders')
  await clickLink(page.getByRole('link', { name: '新規登録' }), '**/orders/new')
  await field(page, '注文番号').fill(orderNumber)
  await selectField(page, '顧客').selectOption({ index: 1 })
  await selectField(page, '販売用商品CD').selectOption({
    label: options.productLabel ?? 'E2E-001 E2E通常商品',
  })
  await field(page, '個数').fill(options.quantity ?? '1')
  await field(page, '出荷先名').fill(options.recipientName ?? 'E2E太郎')
  await field(page, '出荷先住所').fill(options.recipientAddress ?? '東京都千代田区1-1-1')
  await field(page, '配送予定日').fill(dateAfter(options.deliveryDays ?? 14))
  await selectField(page, '支払い方法').selectOption({ label: 'クレジットカード' })
  await page.getByRole('button', { name: '登録する' }).click()
  await page.waitForURL('**/orders')
  await gotoList(page, '/orders', { order_number: orderNumber })
  await expect(row(page, orderNumber)).toBeVisible()
}

// window.confirm を自動で承認する。想定外のダイアログ（alert / prompt や、
// expected に一致しない confirm）は素通りさせず、閉じてテストを落とす
export function acceptDialogs(page: Page, expected?: RegExp) {
  page.on('dialog', (dialog) => {
    if (dialog.type() === 'confirm' && (!expected || expected.test(dialog.message()))) {
      void dialog.accept()
    } else {
      void dialog.dismiss()
      throw new Error(`想定外のダイアログ: ${dialog.type()} ${dialog.message()}`)
    }
  })
}

// 箱割り画面から伝票ページへ移動する（伝票番号リンクをクリック）
export async function gotoSlip(page: Page, slipNumber: string) {
  await page.goto('/packings')
  await page.getByRole('link', { name: slipNumber }).click()
  await page.getByRole('heading', { name: '配送伝票' }).waitFor()
}

// 伝票ページから検品ページへ進み、その箱の全明細を伝票QR＋棚QRで照合する
export async function inspectBox(page: Page, box: SeedBox) {
  await page.getByRole('link', { name: '検品する' }).click()
  const slipInput = page.getByPlaceholder('伝票QRコードの内容を手入力（CHK1:...）')
  const shelfInput = page.getByPlaceholder('棚QRコードの内容を手入力（SHELF1:...）')
  for (let i = 0; i < box.payloads.length; i++) {
    await slipInput.fill(box.payloads[i])
    await shelfInput.fill(box.shelf_payloads[i])
    // 2明細目以降は前回の「検品OK」表示が残っているため、表示の有無だけでは
    // 今回の照合完了を待てない。POST の完了と OK 件数の増加で待つ
    const okBefore = await page.getByText(/検品OK/).count()
    await Promise.all([
      page.waitForResponse(
        (res) => res.url().includes('/inspection/check') && res.request().method() === 'POST',
      ),
      page.getByRole('button', { name: '照合する' }).click(),
    ])
    await expect.poll(async () => page.getByText(/検品OK/).count()).toBeGreaterThan(okBefore)
  }
  await page.getByText('検品完了: 全ての明細が検品済みです').waitFor()
}
