import { Head, router } from '@inertiajs/react'
import { useState } from 'react'
import SalesReportsIndexView, { SalesRow } from './indexView'
import type { Pagination, ValueOption } from '../../types'

// コンテナコンポーネント: 集計条件の変更を担当し、描画は View に委ねる。
// 集計と条件の正規化はサーバー側（Sales::SalesReport）が行う
export default function SalesReportsIndex({
  from,
  to,
  group_by,
  group_label,
  granularity,
  show_granularity,
  grouping_options,
  granularity_options,
  rows,
  pagination,
  total,
  unpriced_line_count,
}: {
  from: string
  to: string
  group_by: string
  group_label: string
  granularity: string
  show_granularity: boolean
  grouping_options: ValueOption[]
  granularity_options: ValueOption[]
  rows: SalesRow[]
  pagination: Pagination
  total: SalesRow
  unpriced_line_count: number
}) {
  const [formFrom, setFormFrom] = useState(from)
  const [formTo, setFormTo] = useState(to)

  const apply = (params: Record<string, string>) => {
    router.get('/sales_report', { from, to, group_by, granularity, ...params })
  }

  const exportParams = new URLSearchParams({ from, to, group_by, granularity })
  const exportHref = `/sales_report/export?${exportParams.toString()}`

  return (
    <>
      <Head title="売上管理" />
      <SalesReportsIndexView
        formFrom={formFrom}
        formTo={formTo}
        groupBy={group_by}
        groupLabel={group_label}
        granularity={granularity}
        showGranularity={show_granularity}
        groupingOptions={grouping_options}
        granularityOptions={granularity_options}
        rows={rows}
        pagination={pagination}
        total={total}
        unpricedLineCount={unpriced_line_count}
        exportHref={exportHref}
        onFormFromChange={setFormFrom}
        onFormToChange={setFormTo}
        onApplyPeriod={() => apply({ from: formFrom, to: formTo })}
        onChangeGroupBy={(value) => apply({ group_by: value })}
        onChangeGranularity={(value) => apply({ granularity: value })}
        onPageChange={(page) => apply({ page: String(page) })}
      />
    </>
  )
}
