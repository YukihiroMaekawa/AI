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
import { Send, Sparkles, TriangleAlert } from 'lucide-react'
import { StatusBadge } from '../../components/ui'
import InquiryChat, { InquiryMessageEntry } from '../../components/InquiryChat'
import { formatDateTime } from '../../lib/format'
import type { Inquiry } from './indexView'
import type { ValueOption } from '../../types'

export type { InquiryMessageEntry }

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
  replyDraftEnabled,
  draft,
  generatingDraft,
  draftError,
  onGenerateDraft,
  onUseDraft,
}: {
  inquiry: InquiryDetail
  senderTypes: ValueOption[]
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
  replyDraftEnabled: boolean
  draft: string
  generatingDraft: boolean
  draftError: string
  onGenerateDraft: () => void
  onUseDraft: () => void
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
        <InquiryChat messages={inquiry.messages} />
      </Card>

      <Card withBorder radius="lg" padding="lg" mb="lg">
        <Stack gap="md">
          <Group justify="space-between">
            <Text fw={600}>AI返信下書き</Text>
            <Button
              variant="light"
              leftSection={<Sparkles size={16} />}
              onClick={onGenerateDraft}
              disabled={!replyDraftEnabled || generatingDraft}
              loading={generatingDraft}
            >
              AIで返信下書きを作る
            </Button>
          </Group>
          {!replyDraftEnabled && (
            <Text size="sm" c="dimmed">
              GEMINI_API_KEY が設定されていないため、AI返信下書きは無効です
            </Text>
          )}
          {draftError && (
            <Alert color="red" icon={<TriangleAlert size={16} />}>
              {draftError}
            </Alert>
          )}
          {draft && (
            <>
              <Text size="sm" style={{ whiteSpace: 'pre-wrap' }}>
                {draft}
              </Text>
              <Text size="sm" c="dimmed">
                下書きは提案です。内容を確認・編集してから送信してください（自動送信はしません）
              </Text>
              <Group justify="flex-end">
                <Button variant="default" onClick={onUseDraft}>
                  メッセージ欄に入れる
                </Button>
              </Group>
            </>
          )}
        </Stack>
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
