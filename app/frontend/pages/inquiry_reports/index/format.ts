// 問い合わせ分析の表示フォーマット。集計値の正はサーバー側で、
// ここでは単位の付け方だけを持つ

export function percent(value: number | null | undefined): string {
  if (value === null || value === undefined) return '—'
  return `${value.toFixed(1)}%`
}

export function hours(value: number | null | undefined): string {
  if (value === null || value === undefined) return '—'
  return `${trimmed(value)}時間`
}

export function days(value: number | null | undefined): string {
  if (value === null || value === undefined) return '—'
  return `${trimmed(value)}日`
}

export function averageCount(value: number | null | undefined): string {
  if (value === null || value === undefined) return '—'
  return `${trimmed(value)}件`
}

function trimmed(value: number): string {
  return String(Number(value.toFixed(1)))
}
