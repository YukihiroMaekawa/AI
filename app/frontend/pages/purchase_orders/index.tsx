import { Head, router } from '@inertiajs/react'
import { useScreenPermissions } from '../../lib/useScreenPermissions'
import PurchaseOrdersIndexView, { PurchaseOrder, PurchaseOrderFilters } from './indexView'
import { confirmAction } from '../../lib/confirm'
import { useListSearch } from '../../lib/useListSearch'
import type { LabeledOption, Pagination, ValueOption } from '../../types'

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
  statuses: ValueOption[]
  filters: PurchaseOrderFilters
}) {
  const permissions = useScreenPermissions('purchase_orders')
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
        permissions={permissions}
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
