import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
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
      <PageTitle mb="lg">棚登録</PageTitle>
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
