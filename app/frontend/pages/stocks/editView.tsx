import { Link } from '@inertiajs/react'
import { Button, Group, NumberInput, Paper, Stack, Text, Title } from '@mantine/core'

const errText = (messages?: string | string[]) =>
  messages ? (Array.isArray(messages) ? messages.join('、') : messages) : undefined

// プレゼンテーションコンポーネント: 値とコールバックだけで描画し、送信処理は持たない
export default function StockEditView({
  stock,
  quantity,
  error,
  processing,
  onQuantityChange,
  onSubmit,
}: {
  stock: {
    id: number
    product_label: string
    shelf_label: string
    quantity: number
    allocated_quantity: number
  }
  quantity: number
  error?: string | string[]
  processing: boolean
  onQuantityChange: (value: number) => void
  onSubmit: () => void
}) {
  return (
    <div>
      <Title order={2} mb="lg">
        在庫数量編集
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
          <Text>{stock.product_label}</Text>
          <Text c="dimmed" size="sm">
            {stock.shelf_label}
          </Text>
          <NumberInput
            label="数量"
            min={0}
            step={1}
            value={quantity}
            onChange={(value) => onQuantityChange(Number(value))}
            error={errText(error)}
            description={`引当済み ${stock.allocated_quantity} 個（この数未満には設定できません）`}
          />
          <Group mt="xs">
            <Button type="submit" loading={processing}>
              更新する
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
