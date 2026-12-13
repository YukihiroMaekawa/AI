import { Head, router, usePage } from '@inertiajs/react'
import { useState } from 'react'
import AiAssistantIndexView, {
  AiAlertEntry,
  AiConversationEntry,
  AiMessageEntry,
} from './indexView'
import { confirmAction } from '../../lib/confirm'
import { errText } from '../../lib/format'

// コンテナコンポーネント: 質問の送信・会話の切り替え・削除を担当し、
// 描画は View に委ねる。回答生成はサーバー側で同期実行される
export default function AiAssistantIndex({
  enabled,
  model,
  conversations,
  conversation,
  messages,
  alerts,
  suggestions,
}: {
  enabled: boolean
  model: string
  conversations: AiConversationEntry[]
  conversation: AiConversationEntry | null
  messages: AiMessageEntry[]
  alerts: AiAlertEntry[]
  suggestions: string[]
}) {
  const { errors } = usePage().props as { errors?: Record<string, string | string[]> }
  const [question, setQuestion] = useState('')
  const [sending, setSending] = useState(false)
  // 「新しい会話」を押したら、次回送信は新規会話として扱う
  const [forceNew, setForceNew] = useState(false)

  const submitQuestion = (text: string) => {
    if (text.trim() === '' || sending) return
    const url =
      conversation && !forceNew
        ? `/ai_assistant/conversations/${conversation.id}/ask`
        : '/ai_assistant/conversations'
    router.post(
      url,
      { question: text },
      {
        onStart: () => setSending(true),
        onFinish: () => setSending(false),
        onSuccess: () => {
          setQuestion('')
          setForceNew(false)
        },
      },
    )
  }

  const submit = () => submitQuestion(question)

  const askSuggestion = (text: string) => {
    setQuestion(text)
    submitQuestion(text)
  }

  // AIの提案は確認ダイアログで承認したときだけ実行する
  const executeProposal = (id: number, summary: string) => {
    confirmAction(`${summary}を実行しますか？`, () => {
      router.post(`/ai_assistant/operation_proposals/${id}/execute`)
    })
  }

  const rejectProposal = (id: number) => {
    router.post(`/ai_assistant/operation_proposals/${id}/reject`)
  }

  const selectConversation = (id: number) => {
    setForceNew(false)
    router.get('/ai_assistant', { conversation_id: id })
  }

  const deleteConversation = (id: number) => {
    confirmAction('この会話を削除しますか？', () => {
      router.delete(`/ai_assistant/conversations/${id}`)
    })
  }

  return (
    <>
      <Head title="AIアシスタント" />
      <AiAssistantIndexView
        enabled={enabled}
        model={model}
        conversations={conversations}
        conversation={forceNew ? null : conversation}
        messages={forceNew ? [] : messages}
        question={question}
        error={errText(errors?.question)}
        sending={sending}
        onQuestionChange={setQuestion}
        onSubmit={submit}
        onNewConversation={() => setForceNew(true)}
        onSelectConversation={selectConversation}
        onDeleteConversation={deleteConversation}
        alerts={alerts}
        suggestions={suggestions}
        onAskSuggestion={askSuggestion}
        onExecuteProposal={executeProposal}
        onRejectProposal={rejectProposal}
      />
    </>
  )
}
