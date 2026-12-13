import { test, expect } from '@playwright/test'
import { acceptDialogs, field, row, uniqueSuffix } from './helpers'

// 顧客へのメール通知（セグメント抽出〜選択送信〜送信履歴）の E2E。
// 送信自体はバッチ（ワーカー）で実行されるため、ここでは受付と
// 履歴表示（送信待ち）までを確認する。
test.describe('メール通知', () => {
  test('セグメントで絞り込んで選択した顧客へ送信でき、履歴に残る', async ({ page }) => {
    acceptDialogs(page)
    const suffix = uniqueSuffix()
    const subject = `E2Eお得情報${suffix}`

    await page.goto('/customer_mails')
    // シード顧客（E2E-CUS、ポイント残高100pt）だけが残る条件で絞り込む
    await field(page, 'ポイント残高（以上）').fill('50')
    // 絞り込みは preserveState: false の再取得で、完了すると件名・本文の
    // 入力がリセットされる。E2E-CUS の行は絞り込み前から見えているため
    // 表示待ちでは完了を待てず、入力後に再取得が完了すると空のまま送信
    // されて詳細画面へ遷移しない（CIで実際に発生）。URLの変化で待つ
    await Promise.all([
      page.waitForURL(/[?&]min_point_balance=50/),
      page.getByRole('button', { name: '絞り込む' }).click(),
    ])
    await expect(row(page, 'E2E-CUS')).toBeVisible()
    await expect(page.getByLabel('E2E-CUS を選択')).toBeChecked()

    await field(page, '件名').fill(subject)
    await field(page, '本文').fill('セール開催中です。ぜひご利用ください。')
    await page.getByRole('button', { name: /へ送信する/ }).click()

    // 詳細画面へ遷移し、送信履歴として顧客と送信待ちステータスが見える
    await page.waitForURL(/\/customer_mails\/\d+$/)
    await expect(page.getByText(subject)).toBeVisible()
    await expect(row(page, 'E2E-CUS')).toContainText('送信待ち')

    // 一覧の送信履歴にも残る
    await page.goto('/customer_mails')
    await expect(row(page, subject)).toBeVisible()
  })
})
