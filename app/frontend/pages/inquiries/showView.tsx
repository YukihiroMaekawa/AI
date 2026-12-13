import { Link } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import {
  Alert,
  Badge,
  Button,
  Card,
  Group,
  NativeSelect,
  Stack,
  Text,
  Textarea,
} from '@mantine/core'
import { Send, TriangleAlert } from 'lucide-react'
import { StatusBadge } from '../../components/ui'
import { formatDateTime } from '../../lib/format'
import type { Inquiry } from './indexView'

export type InquiryMessageEntry = {
  id: number
  sender_type: string
  sender_label: string
  body: string
  created_at: string
}

export type InquiryDetail = Inquiry & { messages: InquiryMessageEntry[] }

// プレゼンテーションコンポーネント: props とコールバックだけで描画する。
// 操作ボタンの出し分けはサーバー側の判定フラグに従う
export default function InquiryShowView({
  inquiry,
  senderTypes,
  senderType,
  body,
  error,
  sending,
  onSenderTypeChange,
  onBodyChange,
  onSubmitMessage,
  onStart,
  onComplete,
  onMarkUnhandled,
  onReopen,
}: {
  inquiry: InquiryDetail
  senderTypes: { value: string; label: string }[]
  senderType: string
  body: string
  error: string | undefined
  sending: boolean
  onSenderTypeChange: (value: string) => void
  onBodyChange: (value: string) => void
  onSubmitMessage: () => void
  onStart: () => void
  onComplete: () => void
  onMarkUnhandled: () => void
  onReopen: () => void
}) {
  return (
    <div>
      <Group justify="space-between" mb="lg">
        <Group gap="sm">
          <PageTitle>{inquiry.subject}</PageTitle>
          <StatusBadge status={inquiry.status} label={inquiry.status_label} />
          <Badge variant="light" color="gray">
            {inquiry.category_label}
          </Badge>
        </Group>
        <Group gap="sm">
          <Button component={Link} href={`/inquiries/${inquiry.id}/edit`} variant="default">
            編集
          </Button>
          <Button component={Link} href="/inquiries" variant="subtle" color="gray">
            一覧に戻る
          </Button>
        </Group>
      </Group>

      {error && (
        <Alert color="red" icon={<TriangleAlert size={16} />} mb="lg">
          {error}
        </Alert>
      )}

      <Card withBorder radius="lg" padding="lg" mb="lg">
        <Stack gap="xs">
          <Text size="sm">
            問い合わせ元: {inquiry.customer_name}
            {inquiry.customer_contact ? `（${inquiry.customer_contact}）` : ''}
          </Text>
          <Text size="sm">
            関連注文:{' '}
            {inquiry.order_number ? (
              <Button
                component={Link}
                href={`/orders?order_number=${inquiry.order_number}`}
                size="xs"
                variant="subtle"
                px={0}
              >
                {inquiry.order_number}
              </Button>
            ) : (
              '-'
            )}
          </Text>
          <Text size="sm" c="dimmed">
            受付日時: {formatDateTime(inquiry.received_at)} / 最終更新日時:{' '}
            {formatDateTime(inquiry.updated_at)}
          </Text>
          <Group gap="sm" mt="sm">
            {inquiry.startable && <Button onClick={onStart}>対応開始</Button>}
            {inquiry.completable && <Button onClick={onComplete}>完了にする</Button>}
            {inquiry.returnable_to_unhandled && (
              <Button variant="default" onClick={onMarkUnhandled}>
                未対応に戻す
              </Button>
            )}
            {inquiry.reopenable && <Button onClick={onReopen}>再開する</Button>}
          </Group>
        </Stack>
      </Card>

      <Card withBorder radius="lg" padding="lg" mb="lg">
        {inquiry.messages.length === 0 ? (
          <Text c="dimmed" size="sm">
            やり取りはまだありません
          </Text>
        ) : (
          <Stack gap="md">
            {inquiry.messages.map((message) => {
              const staff = message.sender_type === 'staff'
              return (
                <div
                  key={message.id}
                  style={{
                    alignSelf: staff ? 'flex-end' : 'flex-start',
                    maxWidth: '80%',
                  }}
                >
                  <Group gap="xs" mb={4} justify={staff ? 'flex-end' : 'flex-start'}>
                    <Badge
                      size="sm"
                      variant={staff ? 'filled' : 'light'}
                      color={staff ? 'teal' : 'blue'}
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
                      staff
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
              )
            })}
          </Stack>
        )}
      </Card>

      <Card withBorder radius="lg" padding="lg">
        <Stack gap="md">
          <NativeSelect
            label="発言者"
            value={senderType}
            onChange={(e) => onSenderTypeChange(e.target.value)}
            data={senderTypes}
            maw={240}
          />
          <Textarea
            label="メッセージ"
            placeholder="やり取りの内容を記録します"
            value={body}
            onChange={(e) => onBodyChange(e.currentTarget.value)}
            autosize
            minRows={3}
            maxRows={8}
          />
          <Group justify="flex-end">
            <Button
              leftSection={<Send size={16} />}
              onClick={onSubmitMessage}
              disabled={sending || body.trim() === ''}
              loading={sending}
            >
              送信
            </Button>
          </Group>
        </Stack>
      </Card>
    </div>
  )
}
