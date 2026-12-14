import { Badge, Group } from '@mantine/core'
import type { HandlingBadge } from '../types'

// 取扱フラグ（危険物・割れ物）のバッジ表示。ラベルと色はサーバーが判定して渡し、
// フロントは表示だけを担当する
export default function HandlingBadges({ badges }: { badges: HandlingBadge[] }) {
  if (badges.length === 0) return null

  return (
    <Group gap={4} component="span">
      {badges.map((badge) => (
        <Badge key={badge.label} size="xs" color={badge.color}>
          {badge.label}
        </Badge>
      ))}
    </Group>
  )
}
