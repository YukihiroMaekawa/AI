import { useForm } from '@inertiajs/react'
import InboundScheduleFormView, {
  InboundScheduleFormData,
  InboundScheduleLineForm,
} from './formView'
import type { LabeledOption } from '../../types'

export type { InboundScheduleFormData, InboundScheduleLineForm } from './formView'

// コンテナコンポーネント: useForm による状態と送信を担当し、描画は View に委ねる
export default function InboundScheduleForm({
  initial,
  suppliers,
  warehouses,
  products,
  url,
  method,
  submitLabel,
  numberReadOnly,
}: {
  initial: InboundScheduleFormData
  suppliers: LabeledOption[]
  warehouses: LabeledOption[]
  products: LabeledOption[]
  url: string
  method: 'post' | 'patch'
  submitLabel: string
  numberReadOnly?: boolean
}) {
  const { data, setData, post, patch, processing, errors } =
    useForm<InboundScheduleFormData>(initial)

  const submit = () => {
    if (method === 'post') post(url)
    else patch(url)
  }

  const changeLine = (
    index: number,
    field: keyof InboundScheduleLineForm,
    value: string | number,
  ) => {
    setData(
      'lines',
      data.lines.map((line, i) => (i === index ? { ...line, [field]: value } : line)),
    )
  }

  return (
    <InboundScheduleFormView
      data={data}
      errors={errors}
      processing={processing}
      suppliers={suppliers}
      warehouses={warehouses}
      products={products}
      submitLabel={submitLabel}
      numberReadOnly={numberReadOnly}
      onFieldChange={(field, value) =>
        setData(field as keyof InboundScheduleFormData, value as never)
      }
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
