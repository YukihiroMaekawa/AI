import { Head, router } from '@inertiajs/react'
import type { Pagination } from '../../types'
import StagnantStockReportsIndexView, { StagnantStockRow } from './indexView'

// コンテナコンポーネント: しきい値の切り替えを担当し、描画は View に委ねる
export default function StagnantStockReportsIndex({
  threshold_days,
  threshold_options,
  rows,
  pagination,
}: {
  threshold_days: number
  threshold_options: number[]
  rows: StagnantStockRow[]
  pagination: Pagination
}) {
  const changeThreshold = (value: string) => {
    router.get('/stagnant_stock_report', { threshold_days: value })
  }

  const exportHref = `/stagnant_stock_report/export?threshold_days=${threshold_days}`

  const movePage = (page: number) => {
    router.get('/stagnant_stock_report', { threshold_days, page }, { preserveState: true })
  }

  return (
    <>
      <Head title="滞留在庫レポート" />
      <StagnantStockReportsIndexView
        thresholdDays={threshold_days}
        thresholdOptions={threshold_options}
        rows={rows}
        pagination={pagination}
        exportHref={exportHref}
        onChangeThreshold={changeThreshold}
        onPageChange={movePage}
      />
    </>
  )
}
