import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import OrderForm, { OrderFormData } from './form'
import type { LabeledOption } from '../../types'

export default function OrderEdit({
  order,
  products,
  customers,
  statuses,
  carriers,
}: {
  order: OrderFormData & { id: number }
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
        customerReadOnly
      />
    </div>
  )
}
