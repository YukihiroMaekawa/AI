import { Alert, Badge, Button, Card, Group, NavLink, SimpleGrid, Stack, Text } from '@mantine/core'
import { FileText, Sparkles, TriangleAlert } from 'lucide-react'
import PageTitle from '../../components/PageTitle'
import { formatDateTime, formatNumber } from '../../lib/format'

export type AiWeeklyReportEntry = {
  id: number
  period_label: string
  generated_at: string
  model: string
}

export type AiWeeklyReportMetricCard = {
  label: string
  value: number
  unit: string
}

export type AiWeeklyReportDetail = AiWeeklyReportEntry & {
  summary: string
  metric_cards: AiWeeklyReportMetricCard[]
}

type ViewProps = {
  enabled: boolean
  model: string
  targetPeriodLabel: string
  targetGenerated: boolean
  reports: AiWeeklyReportEntry[]
  report: AiWeeklyReportDetail | null
  canGenerate: boolean
  generating: boolean
  onSelectReport: (id: number) => void
  onGenerateReport: () => void
}

// プレゼンテーションコンポーネント: props だけで描画し、選択や生成は
// コンテナ側のコールバックに委ねる。指標のラベル・単位・生成済み判定は
// サーバーが決める
export default function AiWeeklyReportsIndexView(props: ViewProps) {
  return (
    <div>
      <Group justify="space-between" mb="xs">
        <PageTitle>AI定期レポート</PageTitle>
        <Badge variant="light" leftSection={<Sparkles size={14} />}>
          {props.model}
        </Badge>
      </Group>
      <Text c="dimmed" size="sm" mb="lg">
        毎週月曜午前8時に、前週の売上・在庫・問い合わせを集計し、AIが要約レポートを生成します
      </Text>

      {!props.enabled && (
        <Alert
          color="yellow"
          icon={<TriangleAlert size={18} />}
          title="AI定期レポートは無効です"
          mb="lg"
        >
          環境変数 GEMINI_API_KEY が設定されていないため、新しいレポートを生成できません。
          過去のレポートは閲覧できます
        </Alert>
      )}

      <Group align="flex-start" gap="lg" wrap="nowrap">
        <ReportList {...props} />
        <Stack flex={1} gap="md">
          <GenerateCard {...props} />
          <ReportDetail {...props} />
        </Stack>
      </Group>
    </div>
  )
}

function ReportList(props: ViewProps) {
  return (
    <Card withBorder radius="lg" padding="md" w={280} style={{ flexShrink: 0 }}>
      <Text fw={600} mb="sm">
        レポート履歴
      </Text>
      {props.reports.length === 0 ? (
        <Text c="dimmed" size="sm">
          レポートはまだありません
        </Text>
      ) : (
        <Stack gap={2}>
          {props.reports.map((entry) => (
            <NavLink
              key={entry.id}
              label={entry.period_label}
              description={formatDateTime(entry.generated_at)}
              active={props.report?.id === entry.id}
              onClick={() => props.onSelectReport(entry.id)}
            />
          ))}
        </Stack>
      )}
    </Card>
  )
}

function GenerateCard(props: ViewProps) {
  return (
    <Card withBorder radius="lg" padding="lg">
      <Group justify="space-between">
        <div>
          <Text fw={600}>前週分（{props.targetPeriodLabel}）</Text>
          <Text c="dimmed" size="sm">
            {props.targetGenerated
              ? '生成済みです。同じ期間のレポートは再生成しません'
              : 'まだ生成されていません。手動で今すぐ生成できます'}
          </Text>
        </div>
        {props.canGenerate && (
          <Button
            leftSection={<FileText size={16} />}
            onClick={props.onGenerateReport}
            disabled={!props.enabled || props.targetGenerated || props.generating}
            loading={props.generating}
          >
            今すぐ生成
          </Button>
        )}
      </Group>
    </Card>
  )
}

function ReportDetail(props: ViewProps) {
  const report = props.report
  return (
    <Card withBorder radius="lg" padding="lg">
      {!report ? (
        <Text c="dimmed" size="sm">
          毎週月曜午前8時の自動生成を待つか、前週分を手動で生成してください
        </Text>
      ) : (
        <Stack gap="md">
          <div>
            <Text fw={700} size="lg">
              {report.period_label}
            </Text>
            <Text c="dimmed" size="sm">
              生成日時: {formatDateTime(report.generated_at)} / モデル: {report.model}
            </Text>
          </div>
          {report.metric_cards.length > 0 && (
            <SimpleGrid cols={{ base: 2, md: 3 }}>
              {report.metric_cards.map((card) => (
                <Card key={card.label} withBorder radius="md" padding="md">
                  <Text c="dimmed" size="xs">
                    {card.label}
                  </Text>
                  <Text fw={700} size="xl">
                    {formatNumber(card.value)}
                    <Text span size="sm" ml={4}>
                      {card.unit}
                    </Text>
                  </Text>
                </Card>
              ))}
            </SimpleGrid>
          )}
          <Text size="sm" style={{ whiteSpace: 'pre-wrap' }}>
            {report.summary}
          </Text>
        </Stack>
      )}
    </Card>
  )
}
