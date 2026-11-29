import { Link } from '@inertiajs/react'
import { Button, Group, NativeSelect, Paper, Stack, TextInput } from '@mantine/core'

export type LocationFormData = { code: string; name: string; warehouse_id: number | string }
const errText = (messages?: string | string[]) =>
  messages ? (Array.isArray(messages) ? messages.join('、') : messages) : undefined

// プレゼンテーションコンポーネント: 値とコールバックだけで描画し、送信処理は持たない
export default function LocationFormView({
  data,
  errors,
  processing,
  warehouses,
  submitLabel,
  codeReadOnly,
  onFieldChange,
  onSubmit,
}: {
  data: LocationFormData
  errors: Partial<Record<keyof LocationFormData, string | string[]>>
  processing: boolean
  warehouses: { id: number; label: string }[]
  submitLabel: string
  codeReadOnly?: boolean
  onFieldChange: (field: keyof LocationFormData, value: string) => void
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
      maw={600}
    >
      <Stack>
        <NativeSelect
          label="倉庫"
          value={data.warehouse_id}
          onChange={(e) => onFieldChange('warehouse_id', e.target.value)}
          data={[
            { value: '', label: '選択してください' },
            ...warehouses.map((w) => ({ value: String(w.id), label: w.label })),
          ]}
          error={errText(errors.warehouse_id)}
        />
        <TextInput
          label="ロケーションコード"
          value={data.code}
          readOnly={codeReadOnly}
          onChange={(e) => onFieldChange('code', e.target.value)}
          error={errText(errors.code)}
        />
        <TextInput
          label="名称"
          value={data.name}
          onChange={(e) => onFieldChange('name', e.target.value)}
          error={errText(errors.name)}
        />
        <Group mt="xs">
          <Button type="submit" loading={processing}>
            {submitLabel}
          </Button>
          <Button component={Link} href="/locations" variant="subtle" color="gray">
            一覧に戻る
          </Button>
        </Group>
      </Stack>
    </Paper>
  )
}
