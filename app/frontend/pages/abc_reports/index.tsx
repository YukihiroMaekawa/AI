import { Head } from '@inertiajs/react'
import type { Pagination } from '../../types'
import { useReportSelector } from '../../lib/useReportSelector'
import AbcReportsIndexView, { AbcRow } from './indexView'

// コンテナコンポーネント: 算出期間の切り替えを担当し、描画は View に委ねる
export default function AbcReportsIndex({
  period_days,
  period_options,
  a_limit_percent,
  b_limit_percent,
  rows,
  pagination,
}: {
  period_days: number
  period_options: number[]
  a_limit_percent: number
  b_limit_percent: number
  rows: AbcRow[]
  pagination: Pagination
}) {
  const { onChangeSelector, onPageChange, exportHref } = useReportSelector(
    '/abc_report',
    'period_days',
    period_days,
  )

  return (
    <>
      <Head title="ABC分析" />
      <AbcReportsIndexView
        periodDays={period_days}
        periodOptions={period_options}
        aLimitPercent={a_limit_percent}
        bLimitPercent={b_limit_percent}
        rows={rows}
        pagination={pagination}
        exportHref={exportHref}
        onChangePeriod={onChangeSelector}
        onPageChange={onPageChange}
      />
    </>
  )
}
