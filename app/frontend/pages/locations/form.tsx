import { useForm } from '@inertiajs/react'
import LocationFormView, { LocationFormData } from './formView'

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
  warehouses: { id: number; label: string }[]
  url: string
  method: 'post' | 'patch'
  submitLabel: string
  codeReadOnly?: boolean
}) {
  const { data, setData, post, patch, processing, errors } = useForm<LocationFormData>(initial)

  const submit = () => {
    if (method === 'post') post(url)
    else patch(url)
  }

  return (
    <LocationFormView
      data={data}
      errors={errors}
      processing={processing}
      warehouses={warehouses}
      submitLabel={submitLabel}
      codeReadOnly={codeReadOnly}
      onFieldChange={(field, value) => setData(field, value)}
      onSubmit={submit}
    />
  )
}
