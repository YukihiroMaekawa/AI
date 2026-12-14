import { Head } from '@inertiajs/react'
import { useReportSelector } from '../../lib/useReportSelector'
import StagnantStockReportsIndexView, { StagnantStockRow } from './indexView'

// コンテナコンポーネント: しきい値の切り替えを担当し、描画は View に委ねる
export default function StagnantStockReportsIndex({
  threshold_days,
  threshold_options,
  rows,
}: {
  threshold_days: number
  threshold_options: number[]
  rows: StagnantStockRow[]
}) {
  const { onChangeSelector, exportHref } = useReportSelector(
    '/stagnant_stock_report',
    'threshold_days',
    threshold_days,
  )

  return (
    <>
      <Head title="滞留在庫レポート" />
      <StagnantStockReportsIndexView
        thresholdDays={threshold_days}
        thresholdOptions={threshold_options}
        rows={rows}
        exportHref={exportHref}
        onChangeThreshold={onChangeSelector}
      />
    </>
  )
}
