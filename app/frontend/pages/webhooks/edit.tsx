import { Head } from '@inertiajs/react'
import WebhookForm, { EventGroup, WebhookFormData } from './form'

export default function WebhookEdit({
  webhook,
  event_groups,
}: {
  webhook: WebhookFormData & { id: number }
  event_groups: EventGroup[]
}) {
  return (
    <div>
      <Head title="Webhook編集" />
      <h1 className="mb-6 text-2xl font-bold tracking-tight text-slate-900">Webhook編集</h1>
      <WebhookForm
        initial={webhook}
        url={`/webhooks/${webhook.id}`}
        method="patch"
        submitLabel="更新する"
        eventGroups={event_groups}
      />
    </div>
  )
}
