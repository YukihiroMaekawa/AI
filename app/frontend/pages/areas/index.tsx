import { Head, router } from '@inertiajs/react'
import { confirmAction } from '../../lib/confirm'
import { useScreenPermissions } from '../../lib/useScreenPermissions'
import type { Pagination } from '../../types'
import AreasIndexView, { Area } from './indexView'

export default function AreasIndex({
  areas,
  pagination,
}: {
  areas: Area[]
  pagination: Pagination
}) {
  const permissions = useScreenPermissions('areas')

  const destroy = (area: Area) => {
    confirmAction(`エリア「${area.name}」を削除しますか？`, () =>
      router.delete(`/areas/${area.id}`),
    )
  }

  return (
    <>
      <Head title="エリアマスター" />
      <AreasIndexView
        permissions={permissions}
        areas={areas}
        pagination={pagination}
        onDelete={destroy}
        onPageChange={(page) => router.get('/areas', { page }, { preserveState: true })}
      />
    </>
  )
}
