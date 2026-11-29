import { useForm } from '@inertiajs/react'
import OrderFormView, { OrderFormData } from './formView'

export type { OrderFormData, Option } from './formView'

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
  products: { id: number; label: string }[]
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
      onFieldChange={(field, value) => setData(field, value as OrderFormData[typeof field])}
      onSubmit={submit}
    />
  )
}
