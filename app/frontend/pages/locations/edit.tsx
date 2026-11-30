import { Head } from '@inertiajs/react'
import LocationForm, { LocationFormData } from './form'
import type { LabeledOption } from '../../types'

export default function LocationEdit({
  location,
  warehouses,
}: {
  location: LocationFormData & { id: number }
  warehouses: LabeledOption[]
}) {
  return (
    <div>
      <Head title="ロケーション編集" />
      <h1 className="mb-6 text-2xl font-bold tracking-tight text-slate-900">ロケーション編集</h1>
      <LocationForm
        initial={location}
        warehouses={warehouses}
        url={`/locations/${location.id}`}
        method="patch"
        submitLabel="更新する"
        codeReadOnly
      />
    </div>
  )
}
