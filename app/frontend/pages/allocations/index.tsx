import { Head, router } from '@inertiajs/react'
import { useScreenPermissions } from '../../lib/useScreenPermissions'
import AllocationListView, { AllocationOrderRow, AllocationResult } from './indexView'
import { confirmAction } from '../../lib/confirm'
import { useBulkSelection } from '../../lib/useBulkSelection'
import type { LabeledOption, Pagination } from '../../types'

// コンテナコンポーネント: 選択状態と引当の実行を担当し、描画は View に委ねる
export default function AllocationList({
  orders,
  pagination,
  result,
  warehouses,
  warehouse_id,
}: {
  orders: AllocationOrderRow[]
  pagination: Pagination
  result: AllocationResult | null
  warehouses: LabeledOption[]
  warehouse_id: number | null
}) {
  const permissions = useScreenPermissions('allocations')
  const { selectedIds, setSelectedIds, toggle, toggleAll, allSelected, isSelectable } =
    useBulkSelection(orders, (o) => o.allocatable)

  const changeWarehouse = (id: string) => {
    setSelectedIds([])
    router.get('/allocations', { warehouse_id: id }, { preserveState: false })
  }

  const allocateOne = (id: number) => router.post(`/allocations/${id}/allocate`, { warehouse_id })

  const release = (order: AllocationOrderRow) => {
    confirmAction(`${order.order_number} の引当を取り消しますか？在庫は元の状態に戻ります。`, () =>
      router.post(`/allocations/${order.id}/release`),
    )
  }

  // ページ移動では選択状態を保持する（一括引当はページを跨いで選択できる）
  const movePage = (page: number) => {
    router.get('/allocations', { warehouse_id, page }, { preserveState: true })
  }

  const bulkAllocate = () =>
    router.post('/allocations/bulk', { order_ids: selectedIds, warehouse_id })

  return (
    <>
      <Head title="在庫引当" />
      <AllocationListView
        permissions={permissions}
        orders={orders}
        pagination={pagination}
        result={result}
        warehouses={warehouses}
        warehouseId={warehouse_id}
        selectedIds={selectedIds}
        allSelected={allSelected}
        isSelectable={isSelectable}
        onToggle={toggle}
        onToggleAll={toggleAll}
        onAllocateOne={allocateOne}
        onBulkAllocate={bulkAllocate}
        onRelease={release}
        onWarehouseChange={changeWarehouse}
        onPageChange={movePage}
      />
    </>
  )
}
