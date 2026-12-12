import { Head, router, usePage } from '@inertiajs/react'
import { useState } from 'react'
import AiAssistantIndexView, { AiConversationEntry, AiMessageEntry } from './indexView'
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
}: {
  enabled: boolean
  model: string
  conversations: AiConversationEntry[]
  conversation: AiConversationEntry | null
  messages: AiMessageEntry[]
}) {
  const { errors } = usePage().props as { errors?: Record<string, string | string[]> }
  const [question, setQuestion] = useState('')
  const [sending, setSending] = useState(false)
  // 「新しい会話」を押したら、次回送信は新規会話として扱う
  const [forceNew, setForceNew] = useState(false)

  const submit = () => {
    if (question.trim() === '' || sending) return
    const url =
      conversation && !forceNew
        ? `/ai_assistant/conversations/${conversation.id}/ask`
        : '/ai_assistant/conversations'
    router.post(
      url,
      { question },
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
      />
    </>
  )
}
