import { Head, router } from '@inertiajs/react'
import StocksIndexView, { StockFilters, StockGroup, StockRow } from './indexView'
import type { Pagination } from '../../components/Pager'
import { confirmAction } from '../../lib/confirm'
import { useListSearch } from '../../lib/useListSearch'
import type { LabeledOption } from '../../types'

// コンテナコンポーネント: 状態と通信（検索・削除）を担当し、描画は View に委ねる
export default function StocksIndex({
  groups,
  pagination,
  locations,
  warehouses,
  filters,
}: {
  groups: StockGroup[]
  pagination: Pagination
  locations: LabeledOption[]
  warehouses: LabeledOption[]
  filters: StockFilters
}) {
  const { form, setForm, search, movePage } = useListSearch('/stocks', filters)

  // CSVエクスポートは現在の一覧と同じ（確定済みの）絞り込み条件でダウンロードする
  const exportHref = `/stocks/export?${new URLSearchParams(filters).toString()}`

  const destroy = (row: StockRow) => {
    confirmAction('この在庫を削除しますか？', () => router.delete(`/stocks/${row.id}`))
  }

  return (
    <>
      <Head title="在庫管理" />
      <StocksIndexView
        groups={groups}
        pagination={pagination}
        locations={locations}
        warehouses={warehouses}
        form={form}
        exportHref={exportHref}
        onFormChange={setForm}
        onSearch={search}
        onDelete={destroy}
        onPageChange={movePage}
      />
    </>
  )
}
