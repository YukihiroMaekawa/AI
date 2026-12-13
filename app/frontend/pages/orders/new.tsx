import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import OrderForm, { OrderFormData } from './form'
import type { LabeledOption, ValueOption } from '../../types'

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
  statuses: ValueOption[]
  carriers: ValueOption[]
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
