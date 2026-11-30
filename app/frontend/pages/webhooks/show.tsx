import { Head, router } from '@inertiajs/react'
import WebhookShowView, { WebhookDelivery, WebhookDetail } from './showView'
import { confirmAction } from '../../lib/confirm'

// コンテナコンポーネント: 通信（再発行・削除）を担当し、描画は View に委ねる
export default function WebhookShow({
  webhook,
  deliveries,
}: {
  webhook: WebhookDetail
  deliveries: WebhookDelivery[]
}) {
  const regenerateSecret = () => {
    confirmAction(
      'シークレットを再発行しますか？（古いシークレットでの署名検証はできなくなります）',
      () => router.post(`/webhooks/${webhook.id}/regenerate_secret`),
    )
  }

  const destroy = () => {
    confirmAction(`Webhook「${webhook.name}」を削除しますか？`, () =>
      router.delete(`/webhooks/${webhook.id}`),
    )
  }

  return (
    <>
      <Head title="Webhook詳細" />
      <WebhookShowView
        webhook={webhook}
        deliveries={deliveries}
        onRegenerateSecret={regenerateSecret}
        onDelete={destroy}
      />
    </>
  )
}
