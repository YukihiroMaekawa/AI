import { formatNumber } from '../../../lib/format'

// ポイントレポートのセクション共通の表示整形
export function points(value: number) {
  return `${formatNumber(value)}pt`
}

export function signedPoints(value: number) {
  return value > 0 ? `+${points(value)}` : points(value)
}

export function percent(value: number | null) {
  return value === null ? '—' : `${value.toFixed(2)}%`
}
