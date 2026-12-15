import { usePage } from '@inertiajs/react'
import type { ScreenPermissions } from '../types'

const NO_PERMISSIONS: ScreenPermissions = {
  read: false,
  create: false,
  update: false,
  destroy: false,
}

// 画面ごとの操作権限（参照・追加・編集・削除）を共有 props から取る。
// 判定はサーバー側が正で、ここはボタンの表示可否にだけ使う
export function useScreenPermissions(screen: string): ScreenPermissions {
  const { auth } = usePage().props
  return auth?.permissions[screen] ?? NO_PERMISSIONS
}
