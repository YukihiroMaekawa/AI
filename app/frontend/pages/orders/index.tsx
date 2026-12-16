import { Head, router } from '@inertiajs/react'
import OrdersIndexView, { Order, OrderFilters } from './indexView'
import { confirmAction } from '../../lib/confirm'
import { csvExportHref } from '../../lib/csvExportHref'
import { useListSearch } from '../../lib/useListSearch'
import { useScreenPermissions } from '../../lib/useScreenPermissions'
import type { LabeledOption, Pagination, ValueOption } from '../../types'

// コンテナコンポーネント: 状態と通信（検索・削除・ページ移動）を担当し、描画は View に委ねる
export default function OrdersIndex({
  orders,
  pagination,
  product_variants: productVariants,
  customers,
  statuses,
  filters,
}: {
  orders: Order[]
  pagination: Pagination
  product_variants: LabeledOption[]
  customers: LabeledOption[]
  statuses: ValueOption[]
  filters: OrderFilters
}) {
  const permissions = useScreenPermissions('orders')
  const { form, setForm, search, movePage } = useListSearch('/orders', filters)

  const exportHref = csvExportHref('/orders', filters)

  const destroy = (order: Order) => {
    confirmAction(`注文「${order.order_number}」を削除しますか？`, () =>
      router.delete(`/orders/${order.id}`),
    )
  }

  return (
    <>
      <Head title="注文一覧" />
      <OrdersIndexView
        permissions={permissions}
        orders={orders}
        pagination={pagination}
        productVariants={productVariants}
        customers={customers}
        statuses={statuses}
        form={form}
        exportHref={exportHref}
        onFormChange={setForm}
        onSearch={search}
        onDelete={destroy}
        onPageChange={movePage}
      />
    </>
  )
}
