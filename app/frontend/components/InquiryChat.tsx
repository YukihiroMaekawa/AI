import { Badge, Card, Group, Stack, Text } from '@mantine/core'
import { formatDateTime } from '../lib/format'

export type InquiryMessageEntry = {
  id: number
  sender_type: string
  sender_label: string
  // 対応者の発言かどうか（サーバー側の判定結果。吹き出しの左右・色分けに使う）
  staff: boolean
  body: string
  created_at: string
}

// 問い合わせのやり取りをチャット形式（問い合わせ元=左・青、対応者=右・緑）で
// 表示する共通コンポーネント。問い合わせ詳細と顧客詳細の履歴で共用する
export default function InquiryChat({ messages }: { messages: InquiryMessageEntry[] }) {
  if (messages.length === 0) {
    return (
      <Text c="dimmed" size="sm">
        やり取りはまだありません
      </Text>
    )
  }

  return (
    <Stack gap="md">
      {messages.map((message) => (
        <div
          key={message.id}
          style={{
            alignSelf: message.staff ? 'flex-end' : 'flex-start',
            maxWidth: '80%',
          }}
        >
          <Group gap="xs" mb={4} justify={message.staff ? 'flex-end' : 'flex-start'}>
            <Badge
              size="sm"
              variant={message.staff ? 'filled' : 'light'}
              color={message.staff ? 'teal' : 'blue'}
            >
              {message.sender_label}
            </Badge>
            <Text c="dimmed" size="xs">
              {formatDateTime(message.created_at)}
            </Text>
          </Group>
          <Card
            withBorder
            radius="lg"
            padding="sm"
            style={
              message.staff
                ? {
                    background:
                      'light-dark(var(--mantine-color-teal-0), var(--mantine-color-dark-6))',
                  }
                : undefined
            }
          >
            <Text size="sm" style={{ whiteSpace: 'pre-wrap' }}>
              {message.body}
            </Text>
          </Card>
        </div>
      ))}
    </Stack>
  )
}
