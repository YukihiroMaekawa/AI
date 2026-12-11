import { Head, router } from '@inertiajs/react'
import PurchaseOrdersIndexView, {
  PurchaseOrder,
  PurchaseOrderFilters,
  Pagination,
} from './indexView'
import { confirmAction } from '../../lib/confirm'
import { useListSearch } from '../../lib/useListSearch'
import type { LabeledOption } from '../../types'

// コンテナコンポーネント: 状態と通信（検索・削除・ページ移動）を担当し、描画は View に委ねる
export default function PurchaseOrdersIndex({
  purchase_orders,
  pagination,
  suppliers,
  warehouses,
  statuses,
  filters,
}: {
  purchase_orders: PurchaseOrder[]
  pagination: Pagination
  suppliers: LabeledOption[]
  warehouses: LabeledOption[]
  statuses: { value: string; label: string }[]
  filters: PurchaseOrderFilters
}) {
  const { form, setForm, search, movePage } = useListSearch('/purchase_orders', filters)

  const destroy = (purchaseOrder: PurchaseOrder) => {
    confirmAction(`発注「${purchaseOrder.order_number}」を削除しますか？`, () =>
      router.delete(`/purchase_orders/${purchaseOrder.id}`),
    )
  }

  return (
    <>
      <Head title="発注一覧" />
      <PurchaseOrdersIndexView
        purchaseOrders={purchase_orders}
        pagination={pagination}
        suppliers={suppliers}
        warehouses={warehouses}
        statuses={statuses}
        form={form}
        onFormChange={setForm}
        onSearch={search}
        onDelete={destroy}
        onPageChange={movePage}
      />
    </>
  )
}
