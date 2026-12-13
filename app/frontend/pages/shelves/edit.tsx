import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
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
      <PageTitle mb="lg">棚編集</PageTitle>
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
