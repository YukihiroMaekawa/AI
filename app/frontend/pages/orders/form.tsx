import { useForm } from '@inertiajs/react'
import OrderFormView, { OrderAmounts, OrderFormData } from './formView'
import { useLineItems } from '../../lib/useLineItems'
import type { LabeledOption, ValueOption } from '../../types'

export type { OrderAmounts, OrderFormData, OrderLineForm } from './formView'

// コンテナコンポーネント: useForm による状態と送信を担当し、描画は View に委ねる
export default function OrderForm({
  initial,
  products,
  customers,
  carriers,
  url,
  method,
  submitLabel,
  numberReadOnly,
  amounts,
  customerReadOnly,
  readOnly,
}: {
  initial: OrderFormData
  products: LabeledOption[]
  customers: LabeledOption[]
  carriers: ValueOption[]
  url: string
  method: 'post' | 'patch'
  submitLabel: string
  numberReadOnly?: boolean
  amounts?: OrderAmounts
  customerReadOnly?: boolean
  readOnly?: boolean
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
      carriers={carriers}
      submitLabel={submitLabel}
      numberReadOnly={numberReadOnly}
      amounts={amounts}
      customerReadOnly={customerReadOnly}
      readOnly={readOnly}
      onFieldChange={(field, value) => setData(field as keyof OrderFormData, value as never)}
      onLineChange={onLineChange}
      onAddLine={onAddLine}
      onRemoveLine={onRemoveLine}
      onSubmit={submit}
    />
  )
}
