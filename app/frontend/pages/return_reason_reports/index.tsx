import { Head, router } from '@inertiajs/react'
import { useState } from 'react'
import ReturnReasonReportsIndexView, { ProductRow, ReasonRow, ReturnSummary } from './indexView'
import type { Pagination } from '../../types'

export default function ReturnReasonReportsIndex({
  from,
  to,
  summary,
  reason_rows,
  product_rows,
  pagination,
}: {
  from: string
  to: string
  summary: ReturnSummary
  reason_rows: ReasonRow[]
  product_rows: ProductRow[]
  pagination: Pagination
}) {
  const [formFrom, setFormFrom] = useState(from)
  const [formTo, setFormTo] = useState(to)

  const apply = (params: Record<string, string>) => {
    router.get('/return_reason_report', { from, to, ...params })
  }

  const exportParams = new URLSearchParams({ from, to })
  const exportHref = `/return_reason_report/export?${exportParams.toString()}`

  return (
    <>
      <Head title="返品理由集計" />
      <ReturnReasonReportsIndexView
        formFrom={formFrom}
        formTo={formTo}
        summary={summary}
        reasonRows={reason_rows}
        productRows={product_rows}
        pagination={pagination}
        exportHref={exportHref}
        onFormFromChange={setFormFrom}
        onFormToChange={setFormTo}
        onApplyPeriod={() => apply({ from: formFrom, to: formTo })}
        onPageChange={(page) => apply({ page: String(page) })}
      />
    </>
  )
}
