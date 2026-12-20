import { Head, router } from '@inertiajs/react'
import { useState } from 'react'
import InquiryReportsIndexView, {
  BucketRow,
  CategoryRow,
  InquiryThemeAnalysis,
  InquirySummary,
  OldestRow,
  TrendRow,
} from './indexView'
import type { Pagination, ValueOption } from '../../types'

// コンテナコンポーネント: 集計条件の変更を担当し、描画は View に委ねる。
// 集計と条件の正規化はサーバー側（Reports::InquiryReport）が行う
export default function InquiryReportsIndex({
  from,
  to,
  granularity,
  granularity_options,
  categories,
  summary,
  category_rows,
  trend_rows,
  pagination,
  message_rows,
  stale_rows,
  oldest_rows,
  theme_analysis,
}: {
  from: string
  to: string
  granularity: string
  granularity_options: ValueOption[]
  categories: ValueOption[]
  summary: InquirySummary
  category_rows: CategoryRow[]
  trend_rows: TrendRow[]
  pagination: Pagination
  message_rows: BucketRow[]
  stale_rows: BucketRow[]
  oldest_rows: OldestRow[]
  theme_analysis: InquiryThemeAnalysis
}) {
  const [formFrom, setFormFrom] = useState(from)
  const [formTo, setFormTo] = useState(to)

  const apply = (params: Record<string, string>, options?: { only: string[] }) => {
    router.get('/inquiry_report', { from, to, granularity, ...params }, options)
  }

  const exportParams = new URLSearchParams({ from, to, granularity })
  const exportHref = `/inquiry_report/export?${exportParams.toString()}`

  return (
    <>
      <Head title="問い合わせ分析" />
      <InquiryReportsIndexView
        formFrom={formFrom}
        formTo={formTo}
        granularity={granularity}
        granularityOptions={granularity_options}
        categories={categories}
        summary={summary}
        categoryRows={category_rows}
        trendRows={trend_rows}
        pagination={pagination}
        messageRows={message_rows}
        staleRows={stale_rows}
        oldestRows={oldest_rows}
        themeAnalysis={theme_analysis}
        exportHref={exportHref}
        onFormFromChange={setFormFrom}
        onFormToChange={setFormTo}
        onApplyPeriod={() => apply({ from: formFrom, to: formTo })}
        onChangeGranularity={(value) => apply({ granularity: value })}
        onPageChange={(page) =>
          apply({ page: String(page) }, { only: ['trend_rows', 'pagination'] })
        }
      />
    </>
  )
}
