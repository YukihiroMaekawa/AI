import { Badge, Group } from '@mantine/core'

// 取扱フラグ（危険物・割れ物）のバッジ表示。ラベルはサーバーが判定して渡し、
// フロントは色付けだけを担当する（危険物=赤、割れ物=橙）
export default function HandlingBadges({ labels }: { labels: string[] }) {
  if (labels.length === 0) return null

  return (
    <Group gap={4} component="span">
      {labels.map((label) => (
        <Badge key={label} size="xs" color={label === '危険物' ? 'red' : 'orange'}>
          {label}
        </Badge>
      ))}
    </Group>
  )
}
