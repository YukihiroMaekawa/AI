import { useMasterForm } from '../../lib/useMasterForm'
import LocationFormView, { LocationFormData } from './formView'
import type { LabeledOption } from '../../types'

export type { LocationFormData } from './formView'

// コンテナコンポーネント: useForm による状態と送信を担当し、描画は View に委ねる
export default function LocationForm({
  initial,
  warehouses,
  url,
  method,
  submitLabel,
  codeReadOnly,
}: {
  initial: LocationFormData
  warehouses: LabeledOption[]
  url: string
  method: 'post' | 'patch'
  submitLabel: string
  codeReadOnly?: boolean
}) {
  const { data, errors, processing, submit, onFieldChange } = useMasterForm(initial, url, method)

  return (
    <LocationFormView
      data={data}
      errors={errors}
      processing={processing}
      warehouses={warehouses}
      submitLabel={submitLabel}
      codeReadOnly={codeReadOnly}
      onFieldChange={onFieldChange}
      onSubmit={submit}
    />
  )
}
