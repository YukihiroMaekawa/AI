import { Head, router } from '@inertiajs/react'
import type { Pagination } from '../../types'
import StockDaysReportsIndexView, { StockDaysRow } from './indexView'

// コンテナコンポーネント: 算出期間の切り替えを担当し、描画は View に委ねる
export default function StockDaysReportsIndex({
  period_days,
  period_options,
  rows,
  pagination,
}: {
  period_days: number
  period_options: number[]
  rows: StockDaysRow[]
  pagination: Pagination
}) {
  const changePeriod = (value: string) => {
    router.get('/stock_days_report', { period_days: value })
  }

  const exportHref = `/stock_days_report/export?period_days=${period_days}`

  const movePage = (page: number) => {
    router.get('/stock_days_report', { period_days, page }, { preserveState: true })
  }

  return (
    <>
      <Head title="在庫日数レポート" />
      <StockDaysReportsIndexView
        periodDays={period_days}
        periodOptions={period_options}
        rows={rows}
        pagination={pagination}
        exportHref={exportHref}
        onChangePeriod={changePeriod}
        onPageChange={movePage}
      />
    </>
  )
}
