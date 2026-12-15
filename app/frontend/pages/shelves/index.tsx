import { Head, router } from '@inertiajs/react'
import { useScreenPermissions } from '../../lib/useScreenPermissions'
import ShelvesIndexView, { LocationOption, Shelf } from './indexView'
import { confirmAction } from '../../lib/confirm'
import type { Pagination } from '../../types'

// コンテナコンポーネント: 通信（絞り込み・削除）を担当し、描画は View に委ねる
export default function ShelvesIndex({
  shelves,
  pagination,
  locations,
  filters,
}: {
  shelves: Shelf[]
  pagination: Pagination
  locations: LocationOption[]
  filters: { location_id: string }
}) {
  const permissions = useScreenPermissions('shelves')
  const filterByLocation = (locationId: string) => {
    router.get('/shelves', { location_id: locationId }, { preserveState: true })
  }

  const movePage = (page: number) => {
    router.get('/shelves', { location_id: filters.location_id, page }, { preserveState: true })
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
        permissions={permissions}
        shelves={shelves}
        pagination={pagination}
        locations={locations}
        filters={filters}
        onFilterChange={filterByLocation}
        onDelete={destroy}
        onPageChange={movePage}
      />
    </>
  )
}
