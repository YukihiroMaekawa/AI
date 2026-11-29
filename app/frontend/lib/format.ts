// 表示フォーマットの共通ヘルパー。各画面でバラバラに書かず、ここに集約する。

// フォームのバリデーションエラーを表示用文字列にする（配列は「、」でつなぐ）
export function errText(messages?: string | string[]): string | undefined {
  return messages ? (Array.isArray(messages) ? messages.join('、') : messages) : undefined
}

// 数値を桁区切りで表示する（例: 1234567 → 1,234,567）
export function formatNumber(value: number | null | undefined): string {
  if (value === null || value === undefined) return '-'
  return value.toLocaleString('ja-JP')
}

// 日付（YYYY-MM-DDなど）を日本語表記にする（例: 2026-12-20 → 2026/12/20）
export function formatDate(value: string | null | undefined): string {
  if (!value) return '-'
  const d = new Date(value)
  return Number.isNaN(d.getTime()) ? value : d.toLocaleDateString('ja-JP')
}

// 日時を日本語表記にする（例: 2026/12/20 15:04:05）。バッチ画面などで使う
export function formatDateTime(value: string | null | undefined): string {
  if (!value) return '-'
  const d = new Date(value)
  return Number.isNaN(d.getTime()) ? value : d.toLocaleString('ja-JP', { hour12: false })
}
