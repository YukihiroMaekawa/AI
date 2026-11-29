import { Link } from '@inertiajs/react'
import { Button, Group, NativeSelect, Paper, Stack, TextInput } from '@mantine/core'

export type ShelfFormData = { location_id: number | string; code: string; name: string }
export type LocationOption = { id: number; label: string }
const errText = (messages?: string | string[]) =>
  messages ? (Array.isArray(messages) ? messages.join('、') : messages) : undefined


// プレゼンテーションコンポーネント: 値とコールバックだけで描画し、送信処理は持たない
export default function ShelfFormView({
  data,
  errors,
  processing,
  locations,
  submitLabel,
  fixedFields,
  onFieldChange,
  onSubmit,
}: {
  data: ShelfFormData
  errors: Partial<Record<keyof ShelfFormData, string | string[]>>
  processing: boolean
  locations: LocationOption[]
  submitLabel: string
  fixedFields?: boolean
  onFieldChange: (field: keyof ShelfFormData, value: string) => void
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
          label="ロケーション"
          value={data.location_id}
          disabled={fixedFields}
          onChange={(e) => onFieldChange('location_id', e.target.value)}
          data={[
            { value: '', label: '選択してください' },
            ...locations.map((loc) => ({ value: String(loc.id), label: loc.label })),
          ]}
          error={errText(errors.location_id)}
        />
        <TextInput
          label="棚コード"
          value={data.code}
          readOnly={fixedFields}
          onChange={(e) => onFieldChange('code', e.target.value)}
          error={errText(errors.code)}
        />
        <TextInput
          label="名称（任意）"
          value={data.name}
          onChange={(e) => onFieldChange('name', e.target.value)}
          error={errText(errors.name)}
        />
        <Group mt="xs">
          <Button type="submit" loading={processing}>
            {submitLabel}
          </Button>
          <Button component={Link} href="/shelves" variant="subtle" color="gray">
            一覧に戻る
          </Button>
        </Group>
      </Stack>
    </Paper>
  )
}
