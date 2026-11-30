import { Head } from '@inertiajs/react'
import LocationForm, { LocationFormData } from './form'
import type { LabeledOption } from '../../types'

export default function LocationNew({
  location,
  warehouses,
}: {
  location: LocationFormData
  warehouses: LabeledOption[]
}) {
  return (
    <div>
      <Head title="ロケーション登録" />
      <h1 className="mb-6 text-2xl font-bold tracking-tight text-slate-900">ロケーション登録</h1>
      <LocationForm
        initial={location}
        warehouses={warehouses}
        url="/locations"
        method="post"
        submitLabel="登録する"
      />
    </div>
  )
}
