import { Link } from '@inertiajs/react'
import { Button, Group, NativeSelect, NumberInput, Paper, Stack, Title } from '@mantine/core'

export type StockFormData = { product_id: string; shelf_id: string; quantity: number }
export type StockOption = { id: number; label: string }
const errText = (messages?: string | string[]) =>
  messages ? (Array.isArray(messages) ? messages.join('、') : messages) : undefined


// プレゼンテーションコンポーネント: 値とコールバックだけで描画し、送信処理は持たない
export default function StockNewView({
  data,
  errors,
  processing,
  products,
  shelves,
  onFieldChange,
  onSubmit,
}: {
  data: StockFormData
  errors: Partial<Record<keyof StockFormData, string | string[]>>
  processing: boolean
  products: StockOption[]
  shelves: StockOption[]
  onFieldChange: (field: keyof StockFormData, value: string | number) => void
  onSubmit: () => void
}) {
  return (
    <div>
      <Title order={2} mb="lg">
        在庫登録
      </Title>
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
            label="商品"
            value={data.product_id}
            onChange={(e) => onFieldChange('product_id', e.target.value)}
            data={[
              { value: '', label: '選択してください' },
              ...products.map((p) => ({ value: String(p.id), label: p.label })),
            ]}
            error={errText(errors.product_id)}
          />
          <NativeSelect
            label="棚"
            value={data.shelf_id}
            onChange={(e) => onFieldChange('shelf_id', e.target.value)}
            data={[
              { value: '', label: '選択してください' },
              ...shelves.map((s) => ({ value: String(s.id), label: s.label })),
            ]}
            error={errText(errors.shelf_id)}
          />
          <NumberInput
            label="数量"
            min={0}
            step={1}
            value={data.quantity}
            onChange={(value) => onFieldChange('quantity', Number(value))}
            error={errText(errors.quantity)}
          />
          <Group mt="xs">
            <Button type="submit" loading={processing}>
              登録する
            </Button>
            <Button component={Link} href="/stocks" variant="subtle" color="gray">
              一覧に戻る
            </Button>
          </Group>
        </Stack>
      </Paper>
    </div>
  )
}
