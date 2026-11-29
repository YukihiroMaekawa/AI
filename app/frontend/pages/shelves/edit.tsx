import { Head } from '@inertiajs/react'
import ShelfForm, { LocationOption, ShelfFormData } from './form'

export default function ShelfEdit({
  shelf,
  locations,
}: {
  shelf: ShelfFormData & { id: number }
  locations: LocationOption[]
}) {
  return (
    <div>
      <Head title="棚編集" />
      <h1 className="mx-auto max-w-xl px-6 pt-6 text-2xl font-bold tracking-tight text-slate-900">棚編集</h1>
      <ShelfForm
        initial={shelf}
        locations={locations}
        url={`/shelves/${shelf.id}`}
        method="patch"
        submitLabel="更新する"
        fixedFields
      />
    </div>
  )
}
