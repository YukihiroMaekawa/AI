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
  card_payment_enabled: cardPaymentEnabled,
}: {
  orders: Order[]
  pagination: Pagination
  product_variants: LabeledOption[]
  customers: LabeledOption[]
  statuses: ValueOption[]
  filters: OrderFilters
  card_payment_enabled: boolean
}) {
  const permissions = useScreenPermissions('orders')
  const { form, setForm, search, movePage } = useListSearch('/orders', filters)

  const exportHref = csvExportHref('/orders', filters)

  // カード登録開始。Stripe Checkout（setup）画面へ外部遷移する
  // （サーバーが inertia_location で遷移先を返す）。登録時に1円与信を
  // 取ってすぐ取り消し、決済は出庫後にバッチで行う
  const cardPayment = (order: Order) => {
    confirmAction(
      `注文「${order.order_number}」のカード登録を開始しますか？（1円与信を取ってすぐ取り消します）`,
      () => router.post(`/orders/${order.id}/card_payment`),
    )
  }

  const issueTickets = (order: Order) => {
    confirmAction(`注文「${order.order_number}」のチケットを発券済みにしますか？`, () =>
      router.post(`/orders/${order.id}/issue_tickets`),
    )
  }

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
        cardPaymentEnabled={cardPaymentEnabled}
        onCardPayment={cardPayment}
        onIssueTickets={issueTickets}
      />
    </>
  )
}
