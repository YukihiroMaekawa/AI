import { Head, router } from '@inertiajs/react'
import AllocationView, { AllocationOrderInfo, AllocationRow, LinePlan } from './allocationView'

// コンテナコンポーネント: 通信（引当倉庫の選択・引当の確定・取消）を担当し、描画は View に委ねる
export default function OrderAllocation({
  order,
  mode,
  rows,
  line_plans,
  sufficient,
  warehouses,
  warehouse_id,
}: {
  order: AllocationOrderInfo
  mode: 'preview' | 'allocated'
  rows?: AllocationRow[]
  line_plans?: LinePlan[]
  sufficient?: boolean
  warehouses?: { id: number; label: string }[]
  warehouse_id?: number | null
}) {
  const changeWarehouse = (id: string) => {
    router.get(`/orders/${order.id}/allocation`, { warehouse_id: id }, { preserveState: false })
  }

  const allocate = () => {
    if (window.confirm('この内訳で引当を確定しますか？')) {
      router.post(`/orders/${order.id}/allocation`, { warehouse_id })
    }
  }

  const release = () => {
    if (window.confirm('引当を取り消しますか？在庫は元の状態に戻ります。')) {
      router.delete(`/orders/${order.id}/allocation`)
    }
  }

  return (
    <>
      <Head title="在庫引当" />
      <AllocationView
        order={order}
        mode={mode}
        rows={rows}
        linePlans={line_plans}
        sufficient={sufficient}
        warehouses={warehouses}
        warehouseId={warehouse_id}
        onWarehouseChange={changeWarehouse}
        onAllocate={allocate}
        onRelease={release}
      />
    </>
  )
}
