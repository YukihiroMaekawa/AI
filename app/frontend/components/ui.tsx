import type { ComponentProps } from 'react'
import { Badge, Table } from '@mantine/core'

// 共通UIコンポーネント

const badgeColors: Record<string, string> = {
  // 注文ステータス
  pending: 'yellow',
  allocated: 'blue',
  packed: 'violet',
  partially_shipped: 'cyan',
  shipped: 'teal',
  partially_returned: 'orange',
  fully_returned: 'red',
  cancelled: 'gray',
  // バッチステータス
  queued: 'gray',
  processing: 'blue',
  completed: 'teal',
  failed: 'red',
  // 伝票出力状態
  exported: 'teal',
  unexported: 'gray',
  // 入庫予定ステータス（pending は注文と共通の黄色）
  received: 'teal',
  // 欠品シミュレーションの判定
  allocatable: 'teal',
  inbound_covered: 'blue',
  shortage: 'red',
  // 問い合わせステータス（completed は他と共通）
  unhandled: 'red',
  in_progress: 'blue',
  // メール送信ステータス（queued / failed はバッチと共通）
  sent: 'teal',
  // 発注ステータス（completed / cancelled は他と共通）
  draft: 'gray',
  ordered: 'blue',
  // 支払い通知ステータス（cancelled は他と共通）
  issued: 'teal',
}

// チャート用の注文ステータス色（ドーナツグラフ等で使う濃淡付きの色名）
export const statusChartColors: Record<string, string> = {
  pending: 'yellow.6',
  allocated: 'blue.6',
  packed: 'violet.6',
  partially_shipped: 'cyan.6',
  shipped: 'teal.6',
  partially_returned: 'orange.6',
  fully_returned: 'red.6',
  cancelled: 'gray.5',
}

export function ScrollableTable(props: ComponentProps<typeof Table>) {
  return (
    <Table.ScrollContainer minWidth={640}>
      <Table {...props} />
    </Table.ScrollContainer>
  )
}

export function StatusBadge({ status, label }: { status: string; label: string }) {
  return (
    <Badge color={badgeColors[status] || 'gray'} variant="light" radius="xl">
      {label}
    </Badge>
  )
}
