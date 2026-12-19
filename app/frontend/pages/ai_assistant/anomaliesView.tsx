import { Alert, Badge, Button, Card, Group, Stack, Text } from '@mantine/core'
import { TriangleAlert } from 'lucide-react'
import { formatDateTime } from '../../lib/format'

export type AiAnomalyEntry = {
  kind: string
  title: string
  recent_count: number
  previous_count: number
  window_days: number
  breakdown: { label: string; count: number }[]
  detail: string | null
  explanation: string | null
  explanation_generated_at: string | null
  can_explain: boolean
}

// 異常検知セクション（プレゼンテーション）。検知の判定・件数・
// 説明生成の可否はサーバーが決め、ここは表示とボタンだけを担う
export default function AnomaliesView({
  anomalies,
  explainingKind,
  onExplain,
}: {
  anomalies: AiAnomalyEntry[]
  explainingKind: string | null
  onExplain: (kind: string) => void
}) {
  if (anomalies.length === 0) return null

  return (
    <Card withBorder radius="lg" padding="lg" mb="lg">
      <Group gap="xs" mb="sm">
        <TriangleAlert size={18} />
        <Text fw={600}>異常検知</Text>
        <Badge color="red" variant="light">
          {anomalies.length}件
        </Badge>
      </Group>
      <Text c="dimmed" size="sm" mb="md">
        直近7日とその前7日を比べて、件数が急増した項目です。
        原因候補は集計データをもとにAIが説明します
      </Text>
      <Stack gap="md">
        {anomalies.map((anomaly) => (
          <AnomalyItem
            key={anomaly.kind}
            anomaly={anomaly}
            explaining={explainingKind === anomaly.kind}
            onExplain={onExplain}
          />
        ))}
      </Stack>
    </Card>
  )
}

function AnomalyItem({
  anomaly,
  explaining,
  onExplain,
}: {
  anomaly: AiAnomalyEntry
  explaining: boolean
  onExplain: (kind: string) => void
}) {
  return (
    <Alert color="red" icon={<TriangleAlert size={16} />} title={anomaly.title}>
      <Text size="sm">
        直近{anomaly.window_days}日で{anomaly.recent_count}件（前{anomaly.window_days}日は
        {anomaly.previous_count}件）
      </Text>
      {anomaly.detail && <Text size="sm">{anomaly.detail}</Text>}
      {anomaly.breakdown.length > 0 && (
        <Text size="sm" c="dimmed">
          内訳: {anomaly.breakdown.map((entry) => `${entry.label} ${entry.count}件`).join(' / ')}
        </Text>
      )}
      {anomaly.explanation ? (
        <Stack gap={4} mt="sm">
          <Text size="sm" style={{ whiteSpace: 'pre-wrap' }}>
            {anomaly.explanation}
          </Text>
          {anomaly.explanation_generated_at && (
            <Text size="xs" c="dimmed">
              生成: {formatDateTime(anomaly.explanation_generated_at)}
            </Text>
          )}
        </Stack>
      ) : (
        <Button
          size="xs"
          variant="light"
          mt="sm"
          disabled={!anomaly.can_explain || explaining}
          loading={explaining}
          onClick={() => onExplain(anomaly.kind)}
        >
          原因候補をAIに説明させる
        </Button>
      )}
    </Alert>
  )
}
