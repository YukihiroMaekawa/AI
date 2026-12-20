import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import { Alert } from '@mantine/core'
import OrderForm, { OrderAmounts, OrderFormData, OrderPointPreview } from './form'
import CardPaymentHistoryView, {
  CardPaymentHistory,
  OrderPayment,
} from './form/CardPaymentHistoryView'
import type { LabeledOption, ValueOption } from '../../types'

export default function OrderEdit({
  order,
  product_variants: productVariants,
  customers,
  carriers,
  payment_methods: paymentMethods,
  delivery_time_slots: deliveryTimeSlots,
  arrival_window_label: arrivalWindowLabel,
  amounts,
  editable,
  point_preview,
  card_payment_histories: cardPaymentHistories,
  order_payment: orderPayment,
}: {
  order: OrderFormData & { id: number }
  amounts: OrderAmounts
  point_preview: OrderPointPreview
  product_variants: LabeledOption[]
  customers: LabeledOption[]
  carriers: ValueOption[]
  payment_methods: ValueOption[]
  delivery_time_slots: ValueOption[]
  arrival_window_label: string | null
  editable: boolean
  card_payment_histories: CardPaymentHistory[]
  order_payment: OrderPayment | null
}) {
  return (
    <div>
      <Head title="注文編集" />
      <PageTitle mb="lg">注文編集</PageTitle>
      {!editable && (
        <Alert color="yellow" mb="md">
          未出荷以外の注文は変更できません。引当済みの場合は先に引当を取り消してください。
        </Alert>
      )}
      {arrivalWindowLabel && (
        <Alert color="blue" mb="md">
          予測到着時間帯: {arrivalWindowLabel}
        </Alert>
      )}
      <OrderForm
        initial={order}
        productVariants={productVariants}
        customers={customers}
        carriers={carriers}
        paymentMethods={paymentMethods}
        deliveryTimeSlots={deliveryTimeSlots}
        url={`/orders/${order.id}`}
        method="patch"
        submitLabel="更新する"
        numberReadOnly
        amounts={amounts}
        customerReadOnly
        readOnly={!editable}
        orderId={order.id}
        initialPointPreview={point_preview}
      />
      <CardPaymentHistoryView histories={cardPaymentHistories} orderPayment={orderPayment} />
    </div>
  )
}
