import { Head, router } from '@inertiajs/react'
import { usePageErrors } from '../../lib/usePageErrors'
import { useState } from 'react'
import InquiryShowView, { InquiryDetail } from './showView'
import { confirmAction } from '../../lib/confirm'
import { errText } from '../../lib/format'
import type { ValueOption } from '../../types'

// コンテナコンポーネント: メッセージ送信と状態遷移の通信を担当し、描画は View に委ねる
export default function InquiryShow({
  inquiry,
  sender_types,
  reply_draft_enabled,
}: {
  inquiry: InquiryDetail
  sender_types: ValueOption[]
  reply_draft_enabled: boolean
}) {
  const errors = usePageErrors()
  const [senderType, setSenderType] = useState('staff')
  const [body, setBody] = useState('')
  const [sending, setSending] = useState(false)
  const [draft, setDraft] = useState('')
  const [generatingDraft, setGeneratingDraft] = useState(false)
  const [draftError, setDraftError] = useState('')

  // AI返信下書きの生成（提案のみ。送信は人が確認してから通常の送信で行う）
  const generateDraft = async () => {
    if (generatingDraft) return
    setGeneratingDraft(true)
    setDraftError('')
    try {
      const token = document.querySelector<HTMLMetaElement>('meta[name="csrf-token"]')?.content
      const res = await fetch(`/inquiries/${inquiry.id}/reply_draft`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', 'X-CSRF-Token': token || '' },
      })
      const data = (await res.json()) as { draft?: string; error?: string }
      if (data.draft) {
        setDraft(data.draft)
      } else {
        setDraftError(data.error ?? '下書きを生成できませんでした')
      }
    } catch {
      setDraftError('下書きを生成できませんでした。時間をおいて再度お試しください')
    } finally {
      setGeneratingDraft(false)
    }
  }

  const useDraft = () => {
    setSenderType('staff')
    setBody(draft)
  }

  const submitMessage = () => {
    if (body.trim() === '' || sending) return
    router.post(
      `/inquiries/${inquiry.id}/messages`,
      { sender_type: senderType, body },
      {
        onStart: () => setSending(true),
        onFinish: () => setSending(false),
        onSuccess: () => setBody(''),
      },
    )
  }

  const transition = (action: string, message: string) => {
    confirmAction(message, () => router.post(`/inquiries/${inquiry.id}/${action}`))
  }

  return (
    <>
      <Head title={`問い合わせ ${inquiry.subject}`} />
      <InquiryShowView
        inquiry={inquiry}
        senderTypes={sender_types}
        senderType={senderType}
        body={body}
        error={errText(errors.base ?? errors.body)}
        sending={sending}
        onSenderTypeChange={setSenderType}
        onBodyChange={setBody}
        onSubmitMessage={submitMessage}
        onStart={() => transition('start', 'この問い合わせを対応中にしますか？')}
        onComplete={() => transition('complete', 'この問い合わせを完了にしますか？')}
        onMarkUnhandled={() => transition('mark_unhandled', 'この問い合わせを未対応に戻しますか？')}
        onReopen={() => transition('reopen', 'この問い合わせを再開しますか？')}
        replyDraftEnabled={reply_draft_enabled}
        draft={draft}
        generatingDraft={generatingDraft}
        draftError={draftError}
        onGenerateDraft={generateDraft}
        onUseDraft={useDraft}
      />
    </>
  )
}
