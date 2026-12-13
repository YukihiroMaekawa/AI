import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import OrderForm, { OrderFormData } from './form'
import type { LabeledOption } from '../../types'

export default function OrderNew({
  order,
  products,
  customers,
  statuses,
  carriers,
}: {
  order: OrderFormData
  products: LabeledOption[]
  customers: LabeledOption[]
  statuses: { value: string; label: string }[]
  carriers: { value: string; label: string }[]
}) {
  return (
    <div>
      <Head title="注文登録" />
      <PageTitle mb="lg">注文登録</PageTitle>
      <OrderForm
        initial={order}
        products={products}
        customers={customers}
        statuses={statuses}
        carriers={carriers}
        url="/orders"
        method="post"
        submitLabel="登録する"
      />
    </div>
  )
}
