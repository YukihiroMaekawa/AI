import { useState } from 'react'
import { Head, router } from '@inertiajs/react'
import AllocationListView, { AllocationOrderRow, AllocationResult } from './indexView'

// コンテナコンポーネント: 選択状態と引当の実行を担当し、描画は View に委ねる
export default function AllocationList({
  orders,
  result,
}: {
  orders: AllocationOrderRow[]
  result: AllocationResult | null
}) {
  const [selectedIds, setSelectedIds] = useState<number[]>([])

  const toggle = (id: number) =>
    setSelectedIds((prev) => (prev.includes(id) ? prev.filter((x) => x !== id) : [...prev, id]))

  const toggleAll = () => {
    const selectable = orders.filter((o) => o.status === 'pending' && o.sufficient).map((o) => o.id)
    setSelectedIds((prev) => (prev.length === selectable.length ? [] : selectable))
  }

  const allocateOne = (id: number) => router.post(`/allocations/${id}/allocate`)

  const bulkAllocate = () => router.post('/allocations/bulk', { order_ids: selectedIds })

  return (
    <>
      <Head title="在庫引当" />
      <AllocationListView
        orders={orders}
        result={result}
        selectedIds={selectedIds}
        onToggle={toggle}
        onToggleAll={toggleAll}
        onAllocateOne={allocateOne}
        onBulkAllocate={bulkAllocate}
      />
    </>
  )
}
