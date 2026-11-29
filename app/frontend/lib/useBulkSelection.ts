import { useState } from 'react'

// チェックボックス付き一覧の選択状態を共通化するフック。
// selectable で「選択可能な行」の条件を呼び出し側が指定する。
// toggleAll は選択可能な行が全て選択中なら全解除、そうでなければ全選択する。
export function useBulkSelection<T extends { id: number }>(
  items: T[],
  selectable: (item: T) => boolean,
) {
  const [selectedIds, setSelectedIds] = useState<number[]>([])

  const toggle = (id: number) =>
    setSelectedIds((prev) => (prev.includes(id) ? prev.filter((x) => x !== id) : [...prev, id]))

  const toggleAll = () => {
    const ids = items.filter(selectable).map((item) => item.id)
    // 件数ではなく「選択可能なIDが全て選択中か」で判定する（選択内容が違うのに
    // 件数だけ一致した場合の誤判定を避ける）
    setSelectedIds((prev) => (ids.every((id) => prev.includes(id)) ? [] : ids))
  }

  return { selectedIds, setSelectedIds, toggle, toggleAll }
}
