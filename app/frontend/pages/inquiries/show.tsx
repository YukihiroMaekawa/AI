import { Head, router, usePage } from '@inertiajs/react'
import { useState } from 'react'
import InquiryShowView, { InquiryDetail } from './showView'
import { confirmAction } from '../../lib/confirm'
import { errText } from '../../lib/format'
import type { ValueOption } from '../../types'

// コンテナコンポーネント: メッセージ送信と状態遷移の通信を担当し、描画は View に委ねる
export default function InquiryShow({
  inquiry,
  sender_types,
}: {
  inquiry: InquiryDetail
  sender_types: ValueOption[]
}) {
  const { errors } = usePage().props as unknown as { errors?: Record<string, string | string[]> }
  const [senderType, setSenderType] = useState('staff')
  const [body, setBody] = useState('')
  const [sending, setSending] = useState(false)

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
        error={errText(errors?.base ?? errors?.body)}
        sending={sending}
        onSenderTypeChange={setSenderType}
        onBodyChange={setBody}
        onSubmitMessage={submitMessage}
        onStart={() => transition('start', 'この問い合わせを対応中にしますか？')}
        onComplete={() => transition('complete', 'この問い合わせを完了にしますか？')}
        onMarkUnhandled={() => transition('mark_unhandled', 'この問い合わせを未対応に戻しますか？')}
        onReopen={() => transition('reopen', 'この問い合わせを再開しますか？')}
      />
    </>
  )
}
