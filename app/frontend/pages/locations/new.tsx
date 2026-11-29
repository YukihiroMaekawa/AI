import { Head } from '@inertiajs/react'
import LocationForm, { LocationFormData } from './form'

export default function LocationNew({ location }: { location: LocationFormData }) {
  return (
    <div>
      <Head title="ロケーション登録" />
      <h1 className="mx-auto max-w-xl px-6 pt-6 text-2xl font-bold tracking-tight text-slate-900">ロケーション登録</h1>
      <LocationForm initial={location} url="/locations" method="post" submitLabel="登録する" />
    </div>
  )
}
