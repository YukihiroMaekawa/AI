import { Head, router } from '@inertiajs/react'
import WebhooksIndexView, { WebhookSummary } from './indexView'
import { confirmAction } from '../../lib/confirm'

// コンテナコンポーネント: 通信（削除）を担当し、描画は View に委ねる
export default function WebhooksIndex({ webhooks }: { webhooks: WebhookSummary[] }) {
  const destroy = (webhook: WebhookSummary) => {
    confirmAction(`Webhook「${webhook.name}」を削除しますか？`, () =>
      router.delete(`/webhooks/${webhook.id}`),
    )
  }

  return (
    <>
      <Head title="Webhook管理" />
      <WebhooksIndexView webhooks={webhooks} onDelete={destroy} />
    </>
  )
}
