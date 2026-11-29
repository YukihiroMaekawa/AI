import { Head, router } from '@inertiajs/react'
import { useState } from 'react'
import OrdersIndexView, { Order, OrderFilters, Pagination } from './indexView'
import { confirmAction } from '../../lib/confirm'

// コンテナコンポーネント: 状態と通信（検索・削除・ページ移動）を担当し、描画は View に委ねる
export default function OrdersIndex({
  orders,
  pagination,
  products,
  statuses,
  filters,
}: {
  orders: Order[]
  pagination: Pagination
  products: { id: number; label: string }[]
  statuses: { value: string; label: string }[]
  filters: OrderFilters
}) {
  const [form, setForm] = useState<OrderFilters>(filters)

  const search = () => {
    router.get('/orders', { ...form }, { preserveState: true })
  }

  const movePage = (page: number) => {
    router.get('/orders', { ...filters, page }, { preserveState: true })
  }

  const destroy = (order: Order) => {
    confirmAction(`注文「${order.order_number}」を削除しますか？`, () => router.delete(`/orders/${order.id}`))
  }

  return (
    <>
      <Head title="注文一覧" />
      <OrdersIndexView
        orders={orders}
        pagination={pagination}
        products={products}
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
