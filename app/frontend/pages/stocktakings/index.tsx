import { useState } from 'react'
import { Head, router } from '@inertiajs/react'
import StocktakingsIndexView, { Stocktaking, StocktakingFilters } from './indexView'
import { useListSearch } from '../../lib/useListSearch'
import { useScreenPermissions } from '../../lib/useScreenPermissions'
import type { LabeledOption, Pagination, ValueOption } from '../../types'

// コンテナコンポーネント: 開始・検索・ページ移動の通信を担当し、描画は View に委ねる
export default function StocktakingsIndex({
  stocktakings,
  pagination,
  warehouses,
  statuses,
  filters,
}: {
  stocktakings: Stocktaking[]
  pagination: Pagination
  warehouses: LabeledOption[]
  statuses: ValueOption[]
  filters: StocktakingFilters
}) {
  const permissions = useScreenPermissions('stocktakings')
  const { form, setForm, search, movePage } = useListSearch('/stocktakings', filters)
  const [startWarehouseId, setStartWarehouseId] = useState('')

  const start = () => {
    router.post('/stocktakings', { warehouse_id: startWarehouseId })
  }

  return (
    <>
      <Head title="棚卸し" />
      <StocktakingsIndexView
        permissions={permissions}
        stocktakings={stocktakings}
        pagination={pagination}
        warehouses={warehouses}
        statuses={statuses}
        form={form}
        startWarehouseId={startWarehouseId}
        onFormChange={setForm}
        onStartWarehouseChange={setStartWarehouseId}
        onStart={start}
        onSearch={search}
        onPageChange={movePage}
      />
    </>
  )
}
