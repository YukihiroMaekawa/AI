import { useForm } from '@inertiajs/react'
import OrderFormView, { OrderAmounts, OrderFormData } from './formView'
import { useLineItems } from '../../lib/useLineItems'
import type { LabeledOption } from '../../types'

export type { OrderAmounts, OrderFormData, OrderLineForm } from './formView'

// コンテナコンポーネント: useForm による状態と送信を担当し、描画は View に委ねる
export default function OrderForm({
  initial,
  products,
  customers,
  statuses,
  carriers,
  url,
  method,
  submitLabel,
  numberReadOnly,
  amounts,
  customerReadOnly,
}: {
  initial: OrderFormData
  products: LabeledOption[]
  customers: LabeledOption[]
  statuses: { value: string; label: string }[]
  carriers: { value: string; label: string }[]
  url: string
  method: 'post' | 'patch'
  submitLabel: string
  numberReadOnly?: boolean
  amounts?: OrderAmounts
  customerReadOnly?: boolean
}) {
  const { data, setData, post, patch, processing, errors } = useForm<OrderFormData>(initial)

  const submit = () => {
    if (method === 'post') post(url)
    else patch(url)
  }

  const { onLineChange, onAddLine, onRemoveLine } = useLineItems(data.lines, (lines) =>
    setData('lines', lines),
  )

  return (
    <OrderFormView
      data={data}
      errors={errors}
      processing={processing}
      products={products}
      customers={customers}
      statuses={statuses}
      carriers={carriers}
      submitLabel={submitLabel}
      numberReadOnly={numberReadOnly}
      amounts={amounts}
      customerReadOnly={customerReadOnly}
      onFieldChange={(field, value) => setData(field as keyof OrderFormData, value as never)}
      onLineChange={onLineChange}
      onAddLine={onAddLine}
      onRemoveLine={onRemoveLine}
      onSubmit={submit}
    />
  )
}
