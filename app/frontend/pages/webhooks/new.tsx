import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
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
      <PageTitle mb="lg">Webhook登録</PageTitle>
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
