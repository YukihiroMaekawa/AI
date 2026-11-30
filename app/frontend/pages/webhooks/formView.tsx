import { Checkbox, Paper, Stack, Switch, Text, TextInput } from '@mantine/core'
import FormActions from '../../components/FormActions'
import { errText } from '../../lib/format'

export type WebhookFormData = {
  name: string
  url: string
  enabled: boolean
  events: string[]
}

export type EventGroup = {
  category: string
  events: { name: string; label: string }[]
}

// プレゼンテーションコンポーネント: 値とコールバックだけで描画し、送信処理は持たない
export default function WebhookFormView({
  data,
  errors,
  processing,
  submitLabel,
  eventGroups,
  onFieldChange,
  onToggleEvent,
  onSubmit,
}: {
  data: WebhookFormData
  errors: Partial<Record<keyof WebhookFormData, string | string[]>>
  processing: boolean
  submitLabel: string
  eventGroups: EventGroup[]
  onFieldChange: (field: 'name' | 'url' | 'enabled', value: string | boolean) => void
  onToggleEvent: (name: string, checked: boolean) => void
  onSubmit: () => void
}) {
  return (
    <Paper
      component="form"
      onSubmit={(e: React.FormEvent) => {
        e.preventDefault()
        onSubmit()
      }}
      withBorder
      radius="md"
      p="lg"
      maw={720}
    >
      <Stack>
        <TextInput
          label="名前"
          value={data.name}
          onChange={(e) => onFieldChange('name', e.target.value)}
          error={errText(errors.name)}
        />
        <TextInput
          label="URL"
          placeholder="https://example.com/webhook"
          value={data.url}
          onChange={(e) => onFieldChange('url', e.target.value)}
          error={errText(errors.url)}
        />
        <Switch
          label="有効"
          checked={data.enabled}
          onChange={(e) => onFieldChange('enabled', e.currentTarget.checked)}
        />
        <div>
          <Text size="sm" fw={500} mb="xs">
            対象イベント
          </Text>
          {errText(errors.events) && (
            <Text size="sm" c="red" mb="xs">
              {errText(errors.events)}
            </Text>
          )}
          <Stack gap="md">
            {eventGroups.map((group) => (
              <div key={group.category}>
                <Text size="sm" c="dimmed" fw={600} mb={4}>
                  {group.category}
                </Text>
                <Stack gap={4}>
                  {group.events.map((event) => (
                    <Checkbox
                      key={event.name}
                      label={`${event.label}（${event.name}）`}
                      checked={data.events.includes(event.name)}
                      onChange={(e) => onToggleEvent(event.name, e.currentTarget.checked)}
                    />
                  ))}
                </Stack>
              </div>
            ))}
          </Stack>
        </div>
        <FormActions submitLabel={submitLabel} processing={processing} backHref="/webhooks" />
      </Stack>
    </Paper>
  )
}
