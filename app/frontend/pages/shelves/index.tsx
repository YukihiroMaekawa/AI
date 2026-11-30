import { Head, router } from '@inertiajs/react'
import ShelvesIndexView, { LocationOption, Shelf } from './indexView'
import { confirmAction } from '../../lib/confirm'

// コンテナコンポーネント: 通信（絞り込み・削除）を担当し、描画は View に委ねる
export default function ShelvesIndex({
  shelves,
  locations,
  filters,
}: {
  shelves: Shelf[]
  locations: LocationOption[]
  filters: { location_id: string }
}) {
  const filterByLocation = (locationId: string) => {
    router.get('/shelves', { location_id: locationId }, { preserveState: true })
  }

  const destroy = (shelf: Shelf) => {
    confirmAction(`棚「${shelf.code}」を削除しますか？`, () =>
      router.delete(`/shelves/${shelf.id}`),
    )
  }

  return (
    <>
      <Head title="棚マスター" />
      <ShelvesIndexView
        shelves={shelves}
        locations={locations}
        filters={filters}
        onFilterChange={filterByLocation}
        onDelete={destroy}
      />
    </>
  )
}
