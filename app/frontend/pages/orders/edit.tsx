import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import OrderForm, { OrderAmounts, OrderFormData } from './form'
import type { LabeledOption } from '../../types'

export default function OrderEdit({
  order,
  products,
  customers,
  statuses,
  carriers,
  amounts,
}: {
  order: OrderFormData & { id: number }
  amounts: OrderAmounts
  products: LabeledOption[]
  customers: LabeledOption[]
  statuses: { value: string; label: string }[]
  carriers: { value: string; label: string }[]
}) {
  return (
    <div>
      <Head title="注文編集" />
      <PageTitle mb="lg">注文編集</PageTitle>
      <OrderForm
        initial={order}
        products={products}
        customers={customers}
        statuses={statuses}
        carriers={carriers}
        url={`/orders/${order.id}`}
        method="patch"
        submitLabel="更新する"
        numberReadOnly
        amounts={amounts}
        customerReadOnly
      />
    </div>
  )
}
