import { useState } from 'react'
import { Head, router } from '@inertiajs/react'
import AllocationListView, { AllocationOrderRow, AllocationResult } from './indexView'
import { confirmAction } from '../../lib/confirm'

// コンテナコンポーネント: 選択状態と引当の実行を担当し、描画は View に委ねる
export default function AllocationList({
  orders,
  result,
  warehouses,
  warehouse_id,
}: {
  orders: AllocationOrderRow[]
  result: AllocationResult | null
  warehouses: { id: number; label: string }[]
  warehouse_id: number | null
}) {
  const [selectedIds, setSelectedIds] = useState<number[]>([])

  const toggle = (id: number) =>
    setSelectedIds((prev) => (prev.includes(id) ? prev.filter((x) => x !== id) : [...prev, id]))

  const toggleAll = () => {
    const selectable = orders.filter((o) => o.status === 'pending' && o.sufficient).map((o) => o.id)
    setSelectedIds((prev) => (prev.length === selectable.length ? [] : selectable))
  }

  const changeWarehouse = (id: string) => {
    setSelectedIds([])
    router.get('/allocations', { warehouse_id: id }, { preserveState: false })
  }

  const allocateOne = (id: number) =>
    router.post(`/allocations/${id}/allocate`, { warehouse_id })

  const release = (order: AllocationOrderRow) => {
    confirmAction(`${order.order_number} の引当を取り消しますか？在庫は元の状態に戻ります。`, () => router.post(`/allocations/${order.id}/release`))
  }

  const bulkAllocate = () =>
    router.post('/allocations/bulk', { order_ids: selectedIds, warehouse_id })

  return (
    <>
      <Head title="在庫引当" />
      <AllocationListView
        orders={orders}
        result={result}
        warehouses={warehouses}
        warehouseId={warehouse_id}
        selectedIds={selectedIds}
        onToggle={toggle}
        onToggleAll={toggleAll}
        onAllocateOne={allocateOne}
        onBulkAllocate={bulkAllocate}
        onRelease={release}
        onWarehouseChange={changeWarehouse}
      />
    </>
  )
}
