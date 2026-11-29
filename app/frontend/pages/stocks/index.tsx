import { Head, router } from '@inertiajs/react'
import { useState } from 'react'
import StocksIndexView, { StockFilters, StockGroup, StockRow } from './indexView'
import { confirmAction } from '../../lib/confirm'

// コンテナコンポーネント: 状態と通信（検索・削除）を担当し、描画は View に委ねる
export default function StocksIndex({
  groups,
  locations,
  warehouses,
  filters,
}: {
  groups: StockGroup[]
  locations: { id: number; label: string }[]
  warehouses: { id: number; label: string }[]
  filters: StockFilters
}) {
  const [form, setForm] = useState<StockFilters>(filters)

  const search = () => {
    router.get('/stocks', { ...form }, { preserveState: true })
  }

  const destroy = (row: StockRow) => {
    confirmAction('この在庫を削除しますか？', () => router.delete(`/stocks/${row.id}`))
  }

  return (
    <>
      <Head title="在庫管理" />
      <StocksIndexView
        groups={groups}
        locations={locations}
        warehouses={warehouses}
        form={form}
        onFormChange={setForm}
        onSearch={search}
        onDelete={destroy}
      />
    </>
  )
}
