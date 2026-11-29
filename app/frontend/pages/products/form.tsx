import { Link, useForm } from '@inertiajs/react'
import { Button, Group, NativeSelect, NumberInput, Paper, Stack, TextInput } from '@mantine/core'

export type ProductFormData = {
  code: string
  name: string
  category: string
  weight_grams: number | string
  packing_type: string
}

export type PackingTypeOption = { value: string; label: string }

const errText = (messages?: string | string[]) =>
  messages ? (Array.isArray(messages) ? messages.join('、') : messages) : undefined

export default function ProductForm({
  initial,
  packingTypes,
  url,
  method,
  submitLabel,
  codeReadOnly,
}: {
  initial: ProductFormData
  packingTypes: PackingTypeOption[]
  url: string
  method: 'post' | 'patch'
  submitLabel: string
  codeReadOnly?: boolean
}) {
  const { data, setData, post, patch, processing, errors } = useForm<ProductFormData>(initial)

  const submit = (e: React.FormEvent) => {
    e.preventDefault()
    if (method === 'post') post(url)
    else patch(url)
  }

  return (
    <Paper component="form" onSubmit={submit} withBorder radius="md" p="lg" maw={600}>
      <Stack>
        <TextInput
          label="商品コード"
          value={data.code}
          readOnly={codeReadOnly}
          onChange={(e) => setData('code', e.target.value)}
          error={errText(errors.code)}
        />
        <TextInput
          label="商品名"
          value={data.name}
          onChange={(e) => setData('name', e.target.value)}
          error={errText(errors.name)}
        />
        <TextInput
          label="カテゴリ"
          value={data.category}
          onChange={(e) => setData('category', e.target.value)}
          error={errText(errors.category)}
        />
        <NumberInput
          label="重量（g）"
          min={1}
          step={1}
          value={data.weight_grams === '' ? '' : Number(data.weight_grams)}
          onChange={(value) => setData('weight_grams', value === '' ? '' : Number(value))}
          error={errText(errors.weight_grams)}
        />
        <NativeSelect
          label="梱包区分"
          value={data.packing_type}
          onChange={(e) => setData('packing_type', e.target.value)}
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
