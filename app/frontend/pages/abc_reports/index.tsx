import { Head, router } from '@inertiajs/react'
import AbcReportsIndexView, { AbcRow } from './indexView'

// コンテナコンポーネント: 算出期間の切り替えを担当し、描画は View に委ねる
export default function AbcReportsIndex({
  period_days,
  period_options,
  rows,
}: {
  period_days: number
  period_options: number[]
  rows: AbcRow[]
}) {
  const changePeriod = (value: string) => {
    router.get('/abc_report', { period_days: value })
  }

  const exportHref = `/abc_report/export?period_days=${period_days}`

  return (
    <>
      <Head title="ABC分析" />
      <AbcReportsIndexView
        periodDays={period_days}
        periodOptions={period_options}
        rows={rows}
        exportHref={exportHref}
        onChangePeriod={changePeriod}
      />
    </>
  )
}
