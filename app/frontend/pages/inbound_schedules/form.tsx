import { useMasterForm } from '../../lib/useMasterForm'
import InboundScheduleFormView, { InboundScheduleFormData } from './formView'
import { useLineItems } from '../../lib/useLineItems'
import type { LabeledOption } from '../../types'

export type { InboundScheduleFormData, InboundScheduleLineForm } from './formView'

// コンテナコンポーネント: useMasterForm による状態と送信を担当し、描画は View に委ねる
export default function InboundScheduleForm({
  initial,
  suppliers,
  warehouses,
  productVariants,
  url,
  method,
  submitLabel,
  numberReadOnly,
}: {
  initial: InboundScheduleFormData
  suppliers: LabeledOption[]
  warehouses: LabeledOption[]
  productVariants: LabeledOption[]
  url: string
  method: 'post' | 'patch'
  submitLabel: string
  numberReadOnly?: boolean
}) {
  const { data, setData, errors, processing, submit, onFieldChange } = useMasterForm(
    initial,
    url,
    method,
  )

  const { onLineChange, onAddLine, onRemoveLine } = useLineItems(
    data.lines,
    (lines) => setData('lines', lines),
    () => ({ product_variant_id: '', quantity: 1 }),
  )

  return (
    <InboundScheduleFormView
      data={data}
      errors={errors}
      processing={processing}
      suppliers={suppliers}
      warehouses={warehouses}
      productVariants={productVariants}
      submitLabel={submitLabel}
      numberReadOnly={numberReadOnly}
      onFieldChange={onFieldChange}
      onLineChange={onLineChange}
      onAddLine={onAddLine}
      onRemoveLine={onRemoveLine}
      onSubmit={submit}
    />
  )
}
