import { Head, router } from '@inertiajs/react'
import { useScreenPermissions } from '../../lib/useScreenPermissions'
import LocationsIndexView, { Location } from './indexView'
import { confirmAction } from '../../lib/confirm'
import type { Pagination } from '../../types'

// コンテナコンポーネント: 通信（削除）を担当し、描画は View に委ねる
export default function LocationsIndex({
  locations,
  pagination,
}: {
  locations: Location[]
  pagination: Pagination
}) {
  const permissions = useScreenPermissions('locations')
  const movePage = (page: number) => {
    router.get('/locations', { page }, { preserveState: true })
  }

  const destroy = (location: Location) => {
    confirmAction(`ロケーション「${location.name}」を削除しますか？`, () =>
      router.delete(`/locations/${location.id}`),
    )
  }

  return (
    <>
      <Head title="ロケーションマスター" />
      <LocationsIndexView
        permissions={permissions}
        locations={locations}
        pagination={pagination}
        onDelete={destroy}
        onPageChange={movePage}
      />
    </>
  )
}
