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
  orders: {
    pending: string
    pending_bulk: string
    insufficient: string
    allocated: string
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
  const date = new Date()
  date.setDate(date.getDate() + days)
  return [
    date.getFullYear(),
    String(date.getMonth() + 1).padStart(2, '0'),
    String(date.getDate()).padStart(2, '0'),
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

// フォームのラベルは htmlFor 未対応のため、ラベル文言の直後にある入力欄を引く。
// 探索範囲は main 内に限定する。レイアウト側（サイドバーの「ロケーション」等）に
// 同じ文言があると、そちらを起点に一覧画面の絞り込み select などを掴んでしまうため
export const field = (page: Page, label: string) =>
  page.locator(
    `xpath=//main//*[normalize-space(text())="${label}"]/following::*[self::input or self::textarea][1]`,
  )

export const selectField = (page: Page, label: string) =>
  page.locator(`xpath=//main//*[normalize-space(text())="${label}"]/following::select[1]`)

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
