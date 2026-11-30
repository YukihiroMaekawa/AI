import { Head } from '@inertiajs/react'
import ShelfForm, { LocationOption, ShelfFormData } from './form'

export default function ShelfNew({
  shelf,
  locations,
}: {
  shelf: ShelfFormData
  locations: LocationOption[]
}) {
  return (
    <div>
      <Head title="棚登録" />
      <h1 className="mb-6 text-2xl font-bold tracking-tight text-slate-900">棚登録</h1>
      <ShelfForm
        initial={shelf}
        locations={locations}
        url="/shelves"
        method="post"
        submitLabel="登録する"
      />
    </div>
  )
}
