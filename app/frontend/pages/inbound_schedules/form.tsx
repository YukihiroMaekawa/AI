import { useForm } from '@inertiajs/react'
import InboundScheduleFormView, { InboundScheduleFormData } from './formView'
import { useLineItems } from '../../lib/useLineItems'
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

  const { onLineChange, onAddLine, onRemoveLine } = useLineItems(data.lines, (lines) =>
    setData('lines', lines),
  )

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
      onLineChange={onLineChange}
      onAddLine={onAddLine}
      onRemoveLine={onRemoveLine}
      onSubmit={submit}
    />
  )
}
