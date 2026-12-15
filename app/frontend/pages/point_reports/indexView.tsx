import { Button, Group, SegmentedControl, Stack, Text } from '@mantine/core'
import { Download } from 'lucide-react'
import PageTitle from '../../components/PageTitle'
import ReportPeriodFormView from '../../components/ReportPeriodFormView'
import ExpiryTableView from './index/ExpiryTableView'
import MovementTableView from './index/MovementTableView'
import RankTableView from './index/RankTableView'
import SummaryView from './index/SummaryView'
import type { ExpiryRow, MovementRow, PointSummary, RankRow } from './index/types'
import type { Pagination, ValueOption } from '../../types'

export type { ExpiryRow, MovementRow, PointSummary, RankRow } from './index/types'

// プレゼンテーションコンポーネント: セクションViewの組み立てだけを担当する
export default function PointReportsIndexView({
  formFrom,
  formTo,
  granularity,
  granularityOptions,
  summary,
  movementRows,
  pagination,
  movementTotal,
  expiryRows,
  rankRows,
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
  summary: PointSummary
  movementRows: MovementRow[]
  pagination: Pagination
  movementTotal: MovementRow
  expiryRows: ExpiryRow[]
  rankRows: RankRow[]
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
        <PageTitle>ポイントレポート</PageTitle>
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
        現在の未使用残高（将来の割引原資）と、指定期間の付与・利用・失効などの動きを集計します
      </Text>

      <SummaryView summary={summary} />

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

      <Stack gap="lg">
        <MovementTableView
          movementRows={movementRows}
          movementTotal={movementTotal}
          pagination={pagination}
          onPageChange={onPageChange}
        />
        <ExpiryTableView expiryRows={expiryRows} />
        <RankTableView rankRows={rankRows} />
      </Stack>
    </div>
  )
}
