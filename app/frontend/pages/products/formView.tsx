import { Link } from '@inertiajs/react'
import { Button, Group, NativeSelect, NumberInput, Paper, Stack, TextInput } from '@mantine/core'

export type ProductFormData = {
  code: string
  name: string
  category: string
  weight_grams: number | string
  packing_type: string
}

export type PackingTypeOption = { value: string; label: string }

export type FormErrors = Partial<Record<keyof ProductFormData, string | string[]>>

const errText = (messages?: string | string[]) =>
  messages ? (Array.isArray(messages) ? messages.join('、') : messages) : undefined

// プレゼンテーションコンポーネント: 値とコールバックだけで描画し、送信処理は持たない
export default function ProductFormView({
  data,
  errors,
  processing,
  packingTypes,
  submitLabel,
  codeReadOnly,
  onFieldChange,
  onSubmit,
}: {
  data: ProductFormData
  errors: FormErrors
  processing: boolean
  packingTypes: PackingTypeOption[]
  submitLabel: string
  codeReadOnly?: boolean
  onFieldChange: (field: keyof ProductFormData, value: string | number) => void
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
        <TextInput
          label="商品コード"
          value={data.code}
          readOnly={codeReadOnly}
          onChange={(e) => onFieldChange('code', e.target.value)}
          error={errText(errors.code)}
        />
        <TextInput
          label="商品名"
          value={data.name}
          onChange={(e) => onFieldChange('name', e.target.value)}
          error={errText(errors.name)}
        />
        <TextInput
          label="カテゴリ"
          value={data.category}
          onChange={(e) => onFieldChange('category', e.target.value)}
          error={errText(errors.category)}
        />
        <NumberInput
          label="重量（g）"
          min={1}
          step={1}
          value={data.weight_grams === '' ? '' : Number(data.weight_grams)}
          onChange={(value) => onFieldChange('weight_grams', value === '' ? '' : Number(value))}
          error={errText(errors.weight_grams)}
        />
        <NativeSelect
          label="梱包区分"
          value={data.packing_type}
          onChange={(e) => onFieldChange('packing_type', e.target.value)}
          data={packingTypes}
          error={errText(errors.packing_type)}
        />
        <Group mt="xs">
          <Button type="submit" loading={processing}>
            {submitLabel}
          </Button>
          <Button component={Link} href="/products" variant="subtle" color="gray">
            一覧に戻る
          </Button>
        </Group>
      </Stack>
    </Paper>
  )
}
