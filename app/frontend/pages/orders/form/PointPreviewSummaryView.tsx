import { Group, Paper, Stack, Text } from '@mantine/core'
import { formatNumber } from '../../../lib/format'
import type { OrderPointPreview } from './types'

// 選択中顧客のポイント表示（残高・期限・利用可能上限・付与見込み）。
// 値はすべてサーバー側（Orders::PointPreview）の計算結果をそのまま出す
export default function PointPreviewSummaryView({
  preview,
  error,
}: {
  preview?: OrderPointPreview | null
  error?: string | null
}) {
  if (error) {
    return (
      <Text size="sm" c="red">
        {error}
      </Text>
    )
  }
  if (!preview) return null
  return (
    <Paper withBorder radius="md" p="sm">
      <Stack gap={2}>
        <Group justify="space-between">
          <Text size="sm">ポイント残高</Text>
          <Text size="sm">
            {formatNumber(preview.point_balance)}pt
            {preview.current_used_points > 0 &&
              `（現在の使用分 ${formatNumber(preview.current_used_points)}pt を含めると利用可能 ${formatNumber(preview.available_points)}pt）`}
          </Text>
        </Group>
        <Group justify="space-between">
          <Text size="sm">期限が近いポイント（{preview.expiring_soon_days}日以内）</Text>
          <Text size="sm">
            {formatNumber(preview.expiring_soon_points)}pt
            {preview.nearest_point_expires_on &&
              `（最短の有効期限 ${preview.nearest_point_expires_on}）`}
          </Text>
        </Group>
        <Group justify="space-between">
          <Text size="sm">利用可能上限</Text>
          <Text size="sm">
            {preview.usable_limit === null
              ? '明細を入力すると表示されます'
              : `${formatNumber(preview.usable_limit)}pt`}
          </Text>
        </Group>
        <Group justify="space-between">
          <Text size="sm">
            付与見込み（{preview.rank_label}・還元率{preview.point_rate_percent}%）
          </Text>
          <Text size="sm">
            {preview.earned_points_estimate === null
              ? '明細を入力すると表示されます'
              : `${formatNumber(preview.earned_points_estimate)}pt`}
          </Text>
        </Group>
      </Stack>
    </Paper>
  )
}
