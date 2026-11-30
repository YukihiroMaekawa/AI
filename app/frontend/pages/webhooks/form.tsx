import { useForm } from '@inertiajs/react'
import WebhookFormView, { EventGroup, WebhookFormData } from './formView'

export type { EventGroup, WebhookFormData } from './formView'

// コンテナコンポーネント: useForm による状態と送信を担当し、描画は View に委ねる。
// 対象イベントは配列なので、チェックの切り替えはここで配列を組み直す
export default function WebhookForm({
  initial,
  url,
  method,
  submitLabel,
  eventGroups,
}: {
  initial: WebhookFormData
  url: string
  method: 'post' | 'patch'
  submitLabel: string
  eventGroups: EventGroup[]
}) {
  const { data, setData, post, patch, processing, errors } = useForm<WebhookFormData>(initial)

  const submit = () => {
    if (method === 'post') post(url)
    else patch(url)
  }

  const onFieldChange = (field: 'name' | 'url' | 'enabled', value: string | boolean) => {
    setData(field, value as never)
  }

  const onToggleEvent = (name: string, checked: boolean) => {
    setData(
      'events',
      checked ? [...data.events, name] : data.events.filter((event) => event !== name),
    )
  }

  return (
    <WebhookFormView
      data={data}
      errors={errors}
      processing={processing}
      submitLabel={submitLabel}
      eventGroups={eventGroups}
      onFieldChange={onFieldChange}
      onToggleEvent={onToggleEvent}
      onSubmit={submit}
    />
  )
}
