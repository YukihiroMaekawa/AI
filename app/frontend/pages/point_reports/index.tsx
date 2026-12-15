import { Head, router } from '@inertiajs/react'
import { useState } from 'react'
import PointReportsIndexView, { ExpiryRow, MovementRow, PointSummary, RankRow } from './indexView'
import type { Pagination, ValueOption } from '../../types'

// コンテナコンポーネント: 集計条件の変更を担当し、描画は View に委ねる。
// 集計と条件の正規化はサーバー側（Reports::PointReport）が行う
export default function PointReportsIndex({
  from,
  to,
  granularity,
  granularity_options,
  summary,
  movement_rows,
  pagination,
  movement_total,
  expiry_rows,
  rank_rows,
}: {
  from: string
  to: string
  granularity: string
  granularity_options: ValueOption[]
  summary: PointSummary
  movement_rows: MovementRow[]
  pagination: Pagination
  movement_total: MovementRow
  expiry_rows: ExpiryRow[]
  rank_rows: RankRow[]
}) {
  const [formFrom, setFormFrom] = useState(from)
  const [formTo, setFormTo] = useState(to)

  const apply = (params: Record<string, string>) => {
    router.get('/point_report', { from, to, granularity, ...params })
  }

  const exportParams = new URLSearchParams({ from, to, granularity })
  const exportHref = `/point_report/export?${exportParams.toString()}`

  return (
    <>
      <Head title="ポイントレポート" />
      <PointReportsIndexView
        formFrom={formFrom}
        formTo={formTo}
        granularity={granularity}
        granularityOptions={granularity_options}
        summary={summary}
        movementRows={movement_rows}
        pagination={pagination}
        movementTotal={movement_total}
        expiryRows={expiry_rows}
        rankRows={rank_rows}
        exportHref={exportHref}
        onFormFromChange={setFormFrom}
        onFormToChange={setFormTo}
        onApplyPeriod={() => apply({ from: formFrom, to: formTo })}
        onChangeGranularity={(value) => apply({ granularity: value })}
        onPageChange={(page) => apply({ page: String(page) })}
      />
    </>
  )
}
