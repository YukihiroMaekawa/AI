import { Badge } from '@mantine/core'

// 共通UIコンポーネント

const badgeColors: Record<string, string> = {
  // 注文ステータス
  pending: 'yellow',
  allocated: 'blue',
  packed: 'violet',
  shipped: 'teal',
  cancelled: 'gray',
  // バッチステータス
  queued: 'gray',
  processing: 'blue',
  completed: 'teal',
  failed: 'red',
  // 伝票出力状態
  exported: 'teal',
  unexported: 'gray',
}

export function StatusBadge({ status, label }: { status: string; label: string }) {
  return (
    <Badge color={badgeColors[status] || 'gray'} variant="light" radius="xl">
      {label}
    </Badge>
  )
}
