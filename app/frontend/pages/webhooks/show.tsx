import { Head, router } from '@inertiajs/react'
import WebhookShowView, { WebhookDelivery, WebhookDetail } from './showView'
import { confirmAction } from '../../lib/confirm'

// コンテナコンポーネント: 通信（再発行・削除）を担当し、描画は View に委ねる
export default function WebhookShow({
  webhook,
  pending_deliveries_count,
  deliveries,
}: {
  webhook: WebhookDetail
  pending_deliveries_count: number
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

  const resend = (deliveryId: number) => {
    confirmAction('この送信を再送しますか？', () =>
      router.post(`/webhooks/${webhook.id}/deliveries/${deliveryId}/resend`),
    )
  }

  return (
    <>
      <Head title="Webhook詳細" />
      <WebhookShowView
        webhook={webhook}
        pendingDeliveriesCount={pending_deliveries_count}
        deliveries={deliveries}
        onRegenerateSecret={regenerateSecret}
        onDelete={destroy}
        onResend={resend}
      />
    </>
  )
}
