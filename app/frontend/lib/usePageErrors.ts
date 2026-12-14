import { usePage } from '@inertiajs/react'
import type { PageErrors } from '../types'

// サーバーが redirect 時に渡したバリデーションエラーを取得する。
// 各画面で usePage().props をキャストせず、ここに集約する
export function usePageErrors(): PageErrors {
  return usePage().props.errors as PageErrors
}
