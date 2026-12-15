import { Head, router } from '@inertiajs/react'
import { useScreenPermissions } from '../../lib/useScreenPermissions'
import StocksIndexView, { StockFilters, StockGroup, StockRow } from './indexView'
import { confirmAction } from '../../lib/confirm'
import { csvExportHref } from '../../lib/csvExportHref'
import { useListSearch } from '../../lib/useListSearch'
import type { LabeledOption, Pagination } from '../../types'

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
  const permissions = useScreenPermissions('stocks')
  const { form, setForm, search, movePage } = useListSearch('/stocks', filters)

  const exportHref = csvExportHref('/stocks', filters)

  const destroy = (row: StockRow) => {
    confirmAction('この在庫を削除しますか？', () => router.delete(`/stocks/${row.id}`))
  }

  return (
    <>
      <Head title="在庫管理" />
      <StocksIndexView
        permissions={permissions}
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
