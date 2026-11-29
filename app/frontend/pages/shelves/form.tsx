import { useMasterForm } from '../../lib/useMasterForm'
import ShelfFormView, { LocationOption, ShelfFormData } from './formView'

export type { ShelfFormData, LocationOption } from './formView'

// コンテナコンポーネント: useForm による状態と送信を担当し、描画は View に委ねる
export default function ShelfForm({
  initial,
  locations,
  url,
  method,
  submitLabel,
  fixedFields,
}: {
  initial: ShelfFormData
  locations: LocationOption[]
  url: string
  method: 'post' | 'patch'
  submitLabel: string
  fixedFields?: boolean
}) {
  const { data, errors, processing, submit, onFieldChange } = useMasterForm(initial, url, method)

  return (
    <ShelfFormView
      data={data}
      errors={errors}
      processing={processing}
      locations={locations}
      submitLabel={submitLabel}
      fixedFields={fixedFields}
      onFieldChange={onFieldChange}
      onSubmit={submit}
    />
  )
}
