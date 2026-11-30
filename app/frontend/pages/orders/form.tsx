import { useForm } from '@inertiajs/react'
import OrderFormView, { OrderFormData, OrderLineForm } from './formView'
import type { LabeledOption } from '../../types'

export type { OrderFormData, OrderLineForm, Option } from './formView'

// コンテナコンポーネント: useForm による状態と送信を担当し、描画は View に委ねる
export default function OrderForm({
  initial,
  products,
  statuses,
  carriers,
  url,
  method,
  submitLabel,
  numberReadOnly,
}: {
  initial: OrderFormData
  products: LabeledOption[]
  statuses: { value: string; label: string }[]
  carriers: { value: string; label: string }[]
  url: string
  method: 'post' | 'patch'
  submitLabel: string
  numberReadOnly?: boolean
}) {
  const { data, setData, post, patch, processing, errors } = useForm<OrderFormData>(initial)

  const submit = () => {
    if (method === 'post') post(url)
    else patch(url)
  }

  const changeLine = (index: number, field: keyof OrderLineForm, value: string | number) => {
    setData(
      'lines',
      data.lines.map((line, i) => (i === index ? { ...line, [field]: value } : line)),
    )
  }

  return (
    <OrderFormView
      data={data}
      errors={errors}
      processing={processing}
      products={products}
      statuses={statuses}
      carriers={carriers}
      submitLabel={submitLabel}
      numberReadOnly={numberReadOnly}
      onFieldChange={(field, value) => setData(field as keyof OrderFormData, value as never)}
      onLineChange={changeLine}
      onAddLine={() => setData('lines', [...data.lines, { product_id: '', quantity: 1 }])}
      onRemoveLine={(index) =>
        setData(
          'lines',
          data.lines.filter((_, i) => i !== index),
        )
      }
      onSubmit={submit}
    />
  )
}
