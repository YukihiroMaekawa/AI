import { Alert, Badge, Button, Card, Group, NavLink, Stack, Text, Textarea } from '@mantine/core'
import PageTitle from '../../components/PageTitle'
import { MessageSquarePlus, Send, Sparkles, Trash2, TriangleAlert } from 'lucide-react'
import { formatDateTime } from '../../lib/format'
import {
  AiChartEntry,
  AiProposalEntry,
  AiTableEntry,
  ChartAttachment,
  ProposalCard,
  TableAttachment,
} from './messageAttachments'
import AnomaliesView, { AiAnomalyEntry } from './anomaliesView'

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
  attachments: { charts?: AiChartEntry[]; tables?: AiTableEntry[] }
  proposals: AiProposalEntry[]
  created_at: string
}

export type AiAlertEntry = {
  color: string
  title: string
  detail: string | null
  suggested_question: string
}

type ViewProps = {
  enabled: boolean
  model: string
  conversations: AiConversationEntry[]
  conversation: AiConversationEntry | null
  messages: AiMessageEntry[]
  question: string
  error: string | undefined
  sending: boolean
  alerts: AiAlertEntry[]
  anomalies: AiAnomalyEntry[]
  explainingKind: string | null
  suggestions: string[]
  onQuestionChange: (value: string) => void
  onSubmit: () => void
  onNewConversation: () => void
  onSelectConversation: (id: number) => void
  onDeleteConversation: (id: number) => void
  onAskSuggestion: (text: string) => void
  onExplainAnomaly: (kind: string) => void
  onExecuteProposal: (id: number, summary: string) => void
  onRejectProposal: (id: number) => void
}

// プレゼンテーションコンポーネント: props だけで描画し、送信や遷移は
// コンテナ側のコールバックに委ねる。有効・無効や提案の実行可否の判定は
// サーバーが決める（pending フラグ）
export default function AiAssistantIndexView(props: ViewProps) {
  const { enabled, model, alerts, suggestions } = props
  return (
    <div>
      <Group justify="space-between" mb="xs">
        <PageTitle>AIアシスタント</PageTitle>
        <Badge variant="light" leftSection={<Sparkles size={14} />}>
          {model}
        </Badge>
      </Group>
      <Text c="dimmed" size="sm" mb="lg">
        在庫・注文・入庫予定などを自然な言葉で照会できます。使い方の質問にも答え、
        引当・箱割りなどは提案として出し、確認して承認したときだけ実行します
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

      {alerts.length > 0 && (
        <Stack gap="xs" mb="lg">
          {alerts.map((alert) => (
            <Alert
              key={alert.title}
              color={alert.color}
              icon={<TriangleAlert size={16} />}
              title={alert.title}
            >
              <Group justify="space-between">
                <Text size="sm">{alert.detail}</Text>
                <Button
                  size="xs"
                  variant="light"
                  disabled={!enabled || props.sending}
                  onClick={() => props.onAskSuggestion(alert.suggested_question)}
                >
                  詳しく聞く
                </Button>
              </Group>
            </Alert>
          ))}
        </Stack>
      )}

      <AnomaliesView
        anomalies={props.anomalies}
        explainingKind={props.explainingKind}
        onExplain={props.onExplainAnomaly}
      />

      <Group align="flex-start" gap="lg" wrap="nowrap">
        <ConversationList {...props} />
        <Stack flex={1} gap="md">
          <MessageList {...props} />
          <Group gap="xs">
            {suggestions.map((suggestion) => (
              <Button
                key={suggestion}
                size="xs"
                variant="light"
                disabled={!enabled || props.sending}
                onClick={() => props.onAskSuggestion(suggestion)}
              >
                {suggestion}
              </Button>
            ))}
          </Group>
          <QuestionForm {...props} />
        </Stack>
      </Group>
    </div>
  )
}

function ConversationList(props: ViewProps) {
  return (
    <Card withBorder radius="lg" padding="md" w={280} style={{ flexShrink: 0 }}>
      <Button
        fullWidth
        variant="default"
        leftSection={<MessageSquarePlus size={16} />}
        onClick={props.onNewConversation}
        mb="sm"
      >
        新しい会話
      </Button>
      {props.conversations.length === 0 ? (
        <Text c="dimmed" size="sm">
          会話履歴はまだありません
        </Text>
      ) : (
        <Stack gap={2}>
          {props.conversations.map((entry) => (
            <NavLink
              key={entry.id}
              label={entry.title}
              description={formatDateTime(entry.updated_at)}
              active={props.conversation?.id === entry.id}
              onClick={() => props.onSelectConversation(entry.id)}
            />
          ))}
        </Stack>
      )}
    </Card>
  )
}

function MessageList(props: ViewProps) {
  return (
    <Card withBorder radius="lg" padding="lg">
      {props.messages.length === 0 ? (
        <Text c="dimmed" size="sm">
          例:「在庫が少ない商品は？」「遅延している注文を教えて」
          「賞味期限が近いロットは？」「返品の手順を教えて」
        </Text>
      ) : (
        <Stack gap="md">
          {props.messages.map((message) => (
            <MessageItem key={message.id} message={message} {...props} />
          ))}
        </Stack>
      )}
    </Card>
  )
}

function MessageItem({ message, ...props }: ViewProps & { message: AiMessageEntry }) {
  return (
    <div>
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
      {(message.attachments?.charts ?? []).map((chart) => (
        <ChartAttachment key={chart.title} chart={chart} />
      ))}
      {(message.attachments?.tables ?? []).map((table) => (
        <TableAttachment key={table.title} table={table} />
      ))}
      {message.proposals.map((proposal) => (
        <ProposalCard key={proposal.id} proposal={proposal} {...props} />
      ))}
      {message.error_message && (
        <Alert color="red" icon={<TriangleAlert size={16} />} mt="xs">
          {message.error_message}
        </Alert>
      )}
    </div>
  )
}

function QuestionForm(props: ViewProps) {
  const conversation = props.conversation
  return (
    <Card withBorder radius="lg" padding="lg">
      <Textarea
        label="質問"
        placeholder="例: 欠品しそうな注文はありますか？"
        value={props.question}
        onChange={(event) => props.onQuestionChange(event.currentTarget.value)}
        disabled={!props.enabled || props.sending}
        error={props.error}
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
            onClick={() => props.onDeleteConversation(conversation.id)}
          >
            この会話を削除
          </Button>
        ) : (
          <span />
        )}
        <Button
          leftSection={<Send size={16} />}
          onClick={props.onSubmit}
          disabled={!props.enabled || props.sending || props.question.trim() === ''}
          loading={props.sending}
        >
          送信
        </Button>
      </Group>
    </Card>
  )
}
