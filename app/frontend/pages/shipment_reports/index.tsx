import { Head, router } from '@inertiajs/react'
import { useState } from 'react'
import ShipmentReportsIndexView, { ShipmentRow } from './indexView'
import type { Pagination } from '../../types'

// コンテナコンポーネント: 集計条件の変更を担当し、描画は View に委ねる。
// 集計と条件の正規化はサーバー側（Reports::ShipmentReport）が行う
export default function ShipmentReportsIndex({
  from,
  to,
  rows,
  pagination,
  total,
}: {
  from: string
  to: string
  rows: ShipmentRow[]
  pagination: Pagination
  total: ShipmentRow
}) {
  const [formFrom, setFormFrom] = useState(from)
  const [formTo, setFormTo] = useState(to)

  const apply = (params: Record<string, string>) => {
    router.get('/shipment_report', { from, to, ...params })
  }

  const exportParams = new URLSearchParams({ from, to })
  const exportHref = `/shipment_report/export?${exportParams.toString()}`

  return (
    <>
      <Head title="出荷レポート" />
      <ShipmentReportsIndexView
        formFrom={formFrom}
        formTo={formTo}
        rows={rows}
        pagination={pagination}
        total={total}
        exportHref={exportHref}
        onFormFromChange={setFormFrom}
        onFormToChange={setFormTo}
        onApplyPeriod={() => apply({ from: formFrom, to: formTo })}
        onPageChange={(page) => apply({ page: String(page) })}
      />
    </>
  )
}
