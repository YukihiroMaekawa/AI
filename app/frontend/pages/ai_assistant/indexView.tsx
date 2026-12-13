import { Alert, Badge, Button, Card, Group, NavLink, Stack, Text, Textarea } from '@mantine/core'
import PageTitle from '../../components/PageTitle'
import { MessageSquarePlus, Send, Sparkles, Trash2, TriangleAlert } from 'lucide-react'
import { formatDateTime } from '../../lib/format'

export type AiConversationEntry = {
  id: number
  title: string
  updated_at: string
}

export type AiMessageEntry = {
  id: number
  role: string
  body: string
  error_message: string | null
  tool_names: string[]
  created_at: string
}

// プレゼンテーションコンポーネント: props だけで描画し、送信や遷移は
// コンテナ側のコールバックに委ねる。有効・無効の判定はサーバーが決める
export default function AiAssistantIndexView({
  enabled,
  model,
  conversations,
  conversation,
  messages,
  question,
  error,
  sending,
  onQuestionChange,
  onSubmit,
  onNewConversation,
  onSelectConversation,
  onDeleteConversation,
}: {
  enabled: boolean
  model: string
  conversations: AiConversationEntry[]
  conversation: AiConversationEntry | null
  messages: AiMessageEntry[]
  question: string
  error: string | undefined
  sending: boolean
  onQuestionChange: (value: string) => void
  onSubmit: () => void
  onNewConversation: () => void
  onSelectConversation: (id: number) => void
  onDeleteConversation: (id: number) => void
}) {
  return (
    <div>
      <Group justify="space-between" mb="xs">
        <PageTitle>AIアシスタント</PageTitle>
        <Badge variant="light" leftSection={<Sparkles size={14} />}>
          {model}
        </Badge>
      </Group>
      <Text c="dimmed" size="sm" mb="lg">
        在庫・注文・入庫予定などを自然な言葉で照会できます。読み取り専用で、業務操作は行いません
      </Text>

      {!enabled && (
        <Alert
          color="yellow"
          icon={<TriangleAlert size={18} />}
          title="AIアシスタントは無効です"
          mb="lg"
        >
          環境変数 GEMINI_API_KEY が設定されていないため、質問を送信できません。 Google AI Studio
          でAPIキーを発行し、サーバーの環境変数に設定して再起動してください
        </Alert>
      )}

      <Group align="flex-start" gap="lg" wrap="nowrap">
        <Card withBorder radius="lg" padding="md" w={280} style={{ flexShrink: 0 }}>
          <Button
            fullWidth
            variant="default"
            leftSection={<MessageSquarePlus size={16} />}
            onClick={onNewConversation}
            mb="sm"
          >
            新しい会話
          </Button>
          {conversations.length === 0 ? (
            <Text c="dimmed" size="sm">
              会話履歴はまだありません
            </Text>
          ) : (
            <Stack gap={2}>
              {conversations.map((entry) => (
                <NavLink
                  key={entry.id}
                  label={entry.title}
                  description={formatDateTime(entry.updated_at)}
                  active={conversation?.id === entry.id}
                  onClick={() => onSelectConversation(entry.id)}
                />
              ))}
            </Stack>
          )}
        </Card>

        <Stack flex={1} gap="md">
          <Card withBorder radius="lg" padding="lg">
            {messages.length === 0 ? (
              <Text c="dimmed" size="sm">
                例:「在庫が少ない商品は？」「遅延している注文を教えて」 「賞味期限が近いロットは？」
              </Text>
            ) : (
              <Stack gap="md">
                {messages.map((message) => (
                  <div key={message.id}>
                    <Group gap="xs" mb={4}>
                      <Badge
                        size="sm"
                        variant={message.role === 'user' ? 'filled' : 'light'}
                        color={message.role === 'user' ? 'blue' : 'teal'}
                      >
                        {message.role === 'user' ? 'あなた' : 'AI'}
                      </Badge>
                      <Text c="dimmed" size="xs">
                        {formatDateTime(message.created_at)}
                      </Text>
                      {message.tool_names.length > 0 && (
                        <Text c="dimmed" size="xs">
                          照会: {message.tool_names.join(', ')}
                        </Text>
                      )}
                    </Group>
                    <Text size="sm" style={{ whiteSpace: 'pre-wrap' }}>
                      {message.body}
                    </Text>
                    {message.error_message && (
                      <Alert color="red" icon={<TriangleAlert size={16} />} mt="xs">
                        {message.error_message}
                      </Alert>
                    )}
                  </div>
                ))}
              </Stack>
            )}
          </Card>

          <Card withBorder radius="lg" padding="lg">
            <Textarea
              label="質問"
              placeholder="例: 欠品しそうな注文はありますか？"
              value={question}
              onChange={(event) => onQuestionChange(event.currentTarget.value)}
              disabled={!enabled || sending}
              error={error}
              autosize
              minRows={2}
              maxRows={6}
            />
            <Group justify="space-between" mt="md">
              {conversation ? (
                <Button
                  variant="subtle"
                  color="red"
                  leftSection={<Trash2 size={16} />}
                  onClick={() => onDeleteConversation(conversation.id)}
                >
                  この会話を削除
                </Button>
              ) : (
                <span />
              )}
              <Button
                leftSection={<Send size={16} />}
                onClick={onSubmit}
                disabled={!enabled || sending || question.trim() === ''}
                loading={sending}
              >
                送信
              </Button>
            </Group>
          </Card>
        </Stack>
      </Group>
    </div>
  )
}
