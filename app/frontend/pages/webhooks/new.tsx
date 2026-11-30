import { Head } from '@inertiajs/react'
import WebhookForm, { EventGroup, WebhookFormData } from './form'

export default function WebhookNew({
  webhook,
  event_groups,
}: {
  webhook: WebhookFormData
  event_groups: EventGroup[]
}) {
  return (
    <div>
      <Head title="Webhook登録" />
      <h1 className="mb-6 text-2xl font-bold tracking-tight text-slate-900">Webhook登録</h1>
      <WebhookForm
        initial={webhook}
        url="/webhooks"
        method="post"
        submitLabel="登録する"
        eventGroups={event_groups}
      />
    </div>
  )
}
