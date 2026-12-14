import { Head } from '@inertiajs/react'
import { useReportSelector } from '../../lib/useReportSelector'
import AbcReportsIndexView, { AbcRow } from './indexView'

// コンテナコンポーネント: 算出期間の切り替えを担当し、描画は View に委ねる
export default function AbcReportsIndex({
  period_days,
  period_options,
  a_limit_percent,
  b_limit_percent,
  rows,
}: {
  period_days: number
  period_options: number[]
  a_limit_percent: number
  b_limit_percent: number
  rows: AbcRow[]
}) {
  const { onChangeSelector, exportHref } = useReportSelector(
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
        exportHref={exportHref}
        onChangePeriod={onChangeSelector}
      />
    </>
  )
}
