import { Head, router } from '@inertiajs/react'
import WarehousesIndexView, { Warehouse } from './indexView'
import { confirmAction } from '../../lib/confirm'
import type { Pagination } from '../../types'

// コンテナコンポーネント: 通信（削除）を担当し、描画は View に委ねる
export default function WarehousesIndex({
  warehouses,
  pagination,
}: {
  warehouses: Warehouse[]
  pagination: Pagination
}) {
  const movePage = (page: number) => {
    router.get('/warehouses', { page }, { preserveState: true })
  }

  const destroy = (warehouse: Warehouse) => {
    confirmAction(`倉庫「${warehouse.name}」を削除しますか？`, () =>
      router.delete(`/warehouses/${warehouse.id}`),
    )
  }

  return (
    <>
      <Head title="倉庫マスター" />
      <WarehousesIndexView
        warehouses={warehouses}
        pagination={pagination}
        onDelete={destroy}
        onPageChange={movePage}
      />
    </>
  )
}
