import { useMasterForm } from '../../lib/useMasterForm'
import WarehouseFormView, { WarehouseFormData } from './formView'
import type { LabeledOption } from '../../types'

export type { WarehouseFormData } from './formView'

// コンテナコンポーネント: useForm による状態と送信を担当し、描画は View に委ねる
export default function WarehouseForm({
  initial,
  areas,
  url,
  method,
  submitLabel,
  codeReadOnly,
}: {
  initial: WarehouseFormData
  areas: LabeledOption[]
  url: string
  method: 'post' | 'patch'
  submitLabel: string
  codeReadOnly?: boolean
}) {
  const { data, errors, processing, submit, onFieldChange, setData } = useMasterForm(
    initial,
    url,
    method,
  )

  return (
    <WarehouseFormView
      data={data}
      errors={errors}
      areas={areas}
      processing={processing}
      submitLabel={submitLabel}
      codeReadOnly={codeReadOnly}
      onFieldChange={onFieldChange}
      onAreaIdsChange={(value) => setData('area_ids', value)}
      onSubmit={submit}
    />
  )
}
