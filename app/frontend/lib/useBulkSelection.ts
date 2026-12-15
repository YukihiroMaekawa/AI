import { useState } from 'react'

// チェックボックス付き一覧の選択状態を共通化するフック。
// selectable で「選択可能な行」の条件を呼び出し側が指定する。
// 全選択判定（allSelected）と行ごとの選択可否（isSelectable）もここが正とし、
// View 側で件数比較や条件の再定義をしない。
// toggleAll は選択可能な行が全て選択中なら全解除、そうでなければ全選択する。
// 初期選択がある画面は initialSelectedIds で渡す（既定は未選択）。
export function useBulkSelection<T extends { id: number }>(
  items: T[],
  selectable: (item: T) => boolean,
  initialSelectedIds: number[] = [],
) {
  const [selectedIds, setSelectedIds] = useState<number[]>(initialSelectedIds)

  const selectableIds = items.filter(selectable).map((item) => item.id)
  // 件数ではなく「選択可能なIDが全て選択中か」で判定する（選択内容が違うのに
  // 件数だけ一致した場合の誤判定を避ける）
  const allSelected =
    selectableIds.length > 0 && selectableIds.every((id) => selectedIds.includes(id))

  const toggle = (id: number) =>
    setSelectedIds((prev) => (prev.includes(id) ? prev.filter((x) => x !== id) : [...prev, id]))

  const toggleAll = () => setSelectedIds(allSelected ? [] : selectableIds)

  return { selectedIds, setSelectedIds, toggle, toggleAll, allSelected, isSelectable: selectable }
}
