import { Link, useForm } from '@inertiajs/react'
import { Button, Group, NativeSelect, NumberInput, Paper, Stack, Textarea, TextInput } from '@mantine/core'
import { DateInput } from '@mantine/dates'

export type OrderFormData = {
  order_number: string
  product_id: number | string
  quantity: number
  recipient_name: string
  recipient_address: string
  recipient_phone: string
  delivery_date: string
  status: string
  carrier: string
}

export type Option = { id?: number; value?: string; label: string }

const errText = (messages?: string | string[]) =>
  messages ? (Array.isArray(messages) ? messages.join('、') : messages) : undefined

export default function OrderForm({
  initial,
  products,
  statuses,
  carriers,
  url,
  method,
  submitLabel,
  numberReadOnly,
}: {
  initial: OrderFormData
  products: { id: number; label: string }[]
  statuses: { value: string; label: string }[]
  carriers: { value: string; label: string }[]
  url: string
  method: 'post' | 'patch'
  submitLabel: string
  numberReadOnly?: boolean
}) {
  const { data, setData, post, patch, processing, errors } = useForm<OrderFormData>(initial)
  const submit = (e: React.FormEvent) => {
    e.preventDefault()
    if (method === 'post') post(url)
    else patch(url)
  }

  return (
    <Paper component="form" onSubmit={submit} withBorder radius="md" p="lg" maw={600}>
      <Stack>
        <TextInput
          label="注文番号"
          value={data.order_number}
          readOnly={numberReadOnly}
          onChange={(e) => setData('order_number', e.target.value)}
          error={errText(errors.order_number)}
        />
        <NativeSelect
          label="商品"
          value={data.product_id}
          onChange={(e) => setData('product_id', e.target.value)}
          data={[
            { value: '', label: '選択してください' },
            ...products.map((p) => ({ value: String(p.id), label: p.label })),
          ]}
          error={errText(errors.product_id)}
        />
        <NumberInput
          label="個数"
          min={1}
          step={1}
          value={data.quantity}
          onChange={(value) => setData('quantity', Number(value))}
          error={errText(errors.quantity)}
        />
        <TextInput
          label="出荷先名"
          value={data.recipient_name}
          onChange={(e) => setData('recipient_name', e.target.value)}
          error={errText(errors.recipient_name)}
        />
        <Textarea
          label="出荷先住所"
          rows={2}
          value={data.recipient_address}
          onChange={(e) => setData('recipient_address', e.target.value)}
          error={errText(errors.recipient_address)}
        />
        <TextInput
          label="電話番号（任意）"
          value={data.recipient_phone}
          onChange={(e) => setData('recipient_phone', e.target.value)}
          error={errText(errors.recipient_phone)}
        />
        <DateInput
          label="配送予定日"
          valueFormat="YYYY-MM-DD"
          value={data.delivery_date || null}
          onChange={(value) => setData('delivery_date', value ?? '')}
          error={errText(errors.delivery_date)}
        />
        <NativeSelect
          label="ステータス"
          value={data.status}
          onChange={(e) => setData('status', e.target.value)}
          data={statuses}
          error={errText(errors.status)}
        />
        <NativeSelect
          label="配送業者"
          value={data.carrier}
          onChange={(e) => setData('carrier', e.target.value)}
          data={carriers}
          error={errText(errors.carrier)}
        />
        <Group mt="xs">
          <Button type="submit" loading={processing}>
            {submitLabel}
          </Button>
          <Button component={Link} href="/orders" variant="subtle" color="gray">
            一覧に戻る
          </Button>
        </Group>
      </Stack>
    </Paper>
  )
}
