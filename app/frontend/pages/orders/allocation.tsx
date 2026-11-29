import { Head, router } from '@inertiajs/react'
import AllocationView, { AllocationOrderInfo, AllocationRow } from './allocationView'

// コンテナコンポーネント: 通信（引当の確定・取消）を担当し、描画は View に委ねる
export default function OrderAllocation({
  order,
  mode,
  rows,
  required,
  total_available,
  sufficient,
}: {
  order: AllocationOrderInfo
  mode: 'preview' | 'allocated'
  rows: AllocationRow[]
  required?: number
  total_available?: number
  sufficient?: boolean
}) {
  const allocate = () => {
    if (window.confirm('この内訳で引当を確定しますか？')) {
      router.post(`/orders/${order.id}/allocation`)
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
        required={required}
        total_available={total_available}
        sufficient={sufficient}
        onAllocate={allocate}
        onRelease={release}
      />
    </>
  )
}
