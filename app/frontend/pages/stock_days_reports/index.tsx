import { Head } from '@inertiajs/react'
import { useReportSelector } from '../../lib/useReportSelector'
import StockDaysReportsIndexView, { StockDaysRow } from './indexView'

// コンテナコンポーネント: 算出期間の切り替えを担当し、描画は View に委ねる
export default function StockDaysReportsIndex({
  period_days,
  period_options,
  rows,
}: {
  period_days: number
  period_options: number[]
  rows: StockDaysRow[]
}) {
  const { onChangeSelector, exportHref } = useReportSelector(
    '/stock_days_report',
    'period_days',
    period_days,
  )

  return (
    <>
      <Head title="在庫日数レポート" />
      <StockDaysReportsIndexView
        periodDays={period_days}
        periodOptions={period_options}
        rows={rows}
        exportHref={exportHref}
        onChangePeriod={onChangeSelector}
      />
    </>
  )
}
