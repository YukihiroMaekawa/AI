import { Head } from '@inertiajs/react'
import OrderForm, { OrderFormData } from './form'
import type { LabeledOption } from '../../types'

export default function OrderNew({
  order,
  products,
  statuses,
  carriers,
}: {
  order: OrderFormData
  products: LabeledOption[]
  statuses: { value: string; label: string }[]
  carriers: { value: string; label: string }[]
}) {
  return (
    <div>
      <Head title="注文登録" />
      <h1 className="mb-6 text-2xl font-bold tracking-tight text-slate-900">注文登録</h1>
      <OrderForm
        initial={order}
        products={products}
        statuses={statuses}
        carriers={carriers}
        url="/orders"
        method="post"
        submitLabel="登録する"
      />
    </div>
  )
}
