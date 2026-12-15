import { Head, router } from '@inertiajs/react'
import { useScreenPermissions } from '../../lib/useScreenPermissions'
import WebhooksIndexView, { WebhookSummary } from './indexView'
import { confirmAction } from '../../lib/confirm'
import type { Pagination } from '../../types'

// コンテナコンポーネント: 通信（削除）を担当し、描画は View に委ねる
export default function WebhooksIndex({
  webhooks,
  pagination,
}: {
  webhooks: WebhookSummary[]
  pagination: Pagination
}) {
  const permissions = useScreenPermissions('webhooks')
  const movePage = (page: number) => {
    router.get('/webhooks', { page }, { preserveState: true })
  }

  const destroy = (webhook: WebhookSummary) => {
    confirmAction(`Webhook「${webhook.name}」を削除しますか？`, () =>
      router.delete(`/webhooks/${webhook.id}`),
    )
  }

  return (
    <>
      <Head title="Webhook管理" />
      <WebhooksIndexView
        permissions={permissions}
        webhooks={webhooks}
        pagination={pagination}
        onDelete={destroy}
        onPageChange={movePage}
      />
    </>
  )
}
