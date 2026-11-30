import { NativeSelect, Paper, Stack, TextInput } from '@mantine/core'
import FormActions from '../../components/FormActions'
import { errText } from '../../lib/format'
import type { LocationOption } from './indexView'

export type ShelfFormData = { location_id: number | string; code: string; name: string }
export type { LocationOption }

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
        <FormActions submitLabel={submitLabel} processing={processing} backHref="/shelves" />
      </Stack>
    </Paper>
  )
}
