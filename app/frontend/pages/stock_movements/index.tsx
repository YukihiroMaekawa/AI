import { Head } from '@inertiajs/react'
import StockMovementsIndexView, { StockMovement, StockMovementFilters } from './indexView'
import { useListSearch } from '../../lib/useListSearch'
import type { Pagination, ValueOption } from '../../types'

// コンテナコンポーネント: 検索・ページ移動の通信を担当し、描画は View に委ねる
export default function StockMovementsIndex({
  movements,
  pagination,
  filters,
  kind_options,
}: {
  movements: StockMovement[]
  pagination: Pagination
  filters: StockMovementFilters
  kind_options: ValueOption[]
}) {
  const { form, setForm, search, movePage } = useListSearch('/stock_movements', filters)

  return (
    <>
      <Head title="在庫移動台帳" />
      <StockMovementsIndexView
        movements={movements}
        pagination={pagination}
        kindOptions={kind_options}
        form={form}
        onFormChange={setForm}
        onSearch={search}
        onPageChange={movePage}
      />
    </>
  )
}
