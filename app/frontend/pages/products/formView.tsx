import { Link } from '@inertiajs/react'
import { Button, Checkbox, Group, NativeSelect, NumberInput, Paper, Stack, Text, TextInput } from '@mantine/core'

export type ProductFormData = {
  code: string
  name: string
  category: string
  weight_grams: number | string
  packing_type: string
  mail_delivery: boolean
  cool_delivery: boolean
  volume_rate: number | string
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
  onFieldChange: (field: keyof ProductFormData, value: string | number | boolean) => void
  onSubmit: () => void
}) {
  const unitsPerBox =
    data.volume_rate === '' || Number(data.volume_rate) <= 0
      ? null
      : Math.floor(100 / Number(data.volume_rate))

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
        <NumberInput
          label="容積率（箱の容量100に対する1個の割合、1〜100）"
          description={unitsPerBox ? `1箱に${unitsPerBox}個まで入ります` : '未設定の場合は空欄'}
          min={1}
          max={100}
          step={1}
          value={data.volume_rate === '' ? '' : Number(data.volume_rate)}
          onChange={(value) => onFieldChange('volume_rate', value === '' ? '' : Number(value))}
          error={errText(errors.volume_rate)}
        />
        <Checkbox
          label="メール便対応"
          checked={data.mail_delivery}
          onChange={(e) => onFieldChange('mail_delivery', e.currentTarget.checked)}
        />
        <Checkbox
          label="クール便が必要"
          checked={data.cool_delivery}
          onChange={(e) => onFieldChange('cool_delivery', e.currentTarget.checked)}
        />
        <Text size="xs" c="dimmed">
          メール便・クール便は商品マスターでの記録用フラグです
        </Text>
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
