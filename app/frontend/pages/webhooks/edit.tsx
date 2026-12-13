import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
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
      <PageTitle mb="lg">Webhook編集</PageTitle>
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
