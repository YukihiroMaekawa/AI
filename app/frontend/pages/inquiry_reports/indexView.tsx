import { Button, Group, SegmentedControl, Stack, Text } from '@mantine/core'
import { Download } from 'lucide-react'
import PageTitle from '../../components/PageTitle'
import ReportPeriodFormView from '../../components/ReportPeriodFormView'
import BucketTableView from './index/BucketTableView'
import CategoryTableView from './index/CategoryTableView'
import OldestTableView from './index/OldestTableView'
import SummaryView from './index/SummaryView'
import ThemeAnalysisView from './index/ThemeAnalysisView'
import TrendTableView from './index/TrendTableView'
import type {
  BucketRow,
  CategoryRow,
  InquirySummary,
  InquiryThemeAnalysis,
  OldestRow,
  TrendRow,
} from './index/types'
import type { Pagination, ValueOption } from '../../types'

export type {
  BucketRow,
  CategoryRow,
  InquirySummary,
  InquiryThemeAnalysis,
  OldestRow,
  TrendRow,
} from './index/types'

// プレゼンテーションコンポーネント: セクションViewの組み立てだけを担当する
export default function InquiryReportsIndexView({
  formFrom,
  formTo,
  granularity,
  granularityOptions,
  categories,
  summary,
  categoryRows,
  trendRows,
  pagination,
  messageRows,
  staleRows,
  oldestRows,
  themeAnalysis,
  exportHref,
  onFormFromChange,
  onFormToChange,
  onApplyPeriod,
  onChangeGranularity,
  onPageChange,
}: {
  formFrom: string
  formTo: string
  granularity: string
  granularityOptions: ValueOption[]
  categories: ValueOption[]
  summary: InquirySummary
  categoryRows: CategoryRow[]
  trendRows: TrendRow[]
  pagination: Pagination
  messageRows: BucketRow[]
  staleRows: BucketRow[]
  oldestRows: OldestRow[]
  themeAnalysis: InquiryThemeAnalysis
  exportHref: string
  onFormFromChange: (value: string) => void
  onFormToChange: (value: string) => void
  onApplyPeriod: () => void
  onChangeGranularity: (value: string) => void
  onPageChange: (page: number) => void
}) {
  return (
    <div>
      <Group justify="space-between" mb="xs">
        <PageTitle>問い合わせ分析</PageTitle>
        <Button
          component="a"
          href={exportHref}
          variant="default"
          leftSection={<Download size={16} />}
        >
          CSVダウンロード
        </Button>
      </Group>
      <Text c="dimmed" size="sm" mb="lg">
        指定期間に受け付けた問い合わせの分類・推移・対応時間・注文との関係・発言数と、
        現在の未対応の滞留を集計します
      </Text>

      <ReportPeriodFormView
        fromLabel="集計期間（から）"
        toLabel="集計期間（まで）"
        formFrom={formFrom}
        formTo={formTo}
        onFormFromChange={onFormFromChange}
        onFormToChange={onFormToChange}
        onApplyPeriod={onApplyPeriod}
      >
        <div>
          <Text size="sm" mb={4}>
            粒度
          </Text>
          <SegmentedControl
            value={granularity}
            onChange={onChangeGranularity}
            data={granularityOptions}
          />
        </div>
      </ReportPeriodFormView>

      <SummaryView summary={summary} />

      <Stack gap="lg">
        <ThemeAnalysisView analysis={themeAnalysis} />
        <CategoryTableView rows={categoryRows} />
        <TrendTableView
          rows={trendRows}
          categories={categories}
          pagination={pagination}
          onPageChange={onPageChange}
        />
        <BucketTableView
          title="発言数の分布"
          note="1件あたりのやり取りの往復数です。多い区分は案内の不足を示すことがあります"
          rows={messageRows}
        />
        <BucketTableView
          title="未対応の滞留日数"
          note="現在時点の未対応が対象です（集計期間では絞りません）"
          rows={staleRows}
        />
        <OldestTableView rows={oldestRows} />
      </Stack>
    </div>
  )
}
