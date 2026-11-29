import { router } from '@inertiajs/react'
import { useState } from 'react'

// 一覧画面共通の検索フォーム状態と、検索・ページ移動の通信。
// 検索は入力中のフォーム値で、ページ移動は現在の確定条件（filters）で行う。
export function useListSearch<T extends Record<string, string>>(path: string, filters: T) {
  const [form, setForm] = useState<T>(filters)

  const search = () => {
    router.get(path, { ...form }, { preserveState: true })
  }

  const movePage = (page: number) => {
    router.get(path, { ...filters, page }, { preserveState: true })
  }

  return { form, setForm, search, movePage }
}
