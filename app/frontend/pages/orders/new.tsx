import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import OrderForm, { OrderFormData } from './form'
import type { LabeledOption, ValueOption } from '../../types'

export default function OrderNew({
  order,
  product_variants: productVariants,
  customers,
  carriers,
  payment_methods: paymentMethods,
  delivery_time_slots: deliveryTimeSlots,
}: {
  order: OrderFormData
  product_variants: LabeledOption[]
  customers: LabeledOption[]
  carriers: ValueOption[]
  payment_methods: ValueOption[]
  delivery_time_slots: ValueOption[]
}) {
  return (
    <div>
      <Head title="注文登録" />
      <PageTitle mb="lg">注文登録</PageTitle>
      <OrderForm
        initial={order}
        productVariants={productVariants}
        customers={customers}
        carriers={carriers}
        paymentMethods={paymentMethods}
        deliveryTimeSlots={deliveryTimeSlots}
        url="/orders"
        method="post"
        submitLabel="登録する"
      />
    </div>
  )
}
