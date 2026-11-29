import { Head } from '@inertiajs/react'
import LocationForm, { LocationFormData } from './form'

export default function LocationEdit({
  location,
}: {
  location: LocationFormData & { id: number }
}) {
  return (
    <div>
      <Head title="ロケーション編集" />
      <h1 className="mx-auto max-w-xl px-6 pt-6 text-2xl font-bold tracking-tight text-slate-900">ロケーション編集</h1>
      <LocationForm
        initial={location}
        url={`/locations/${location.id}`}
        method="patch"
        submitLabel="更新する"
        codeReadOnly
      />
    </div>
  )
}
