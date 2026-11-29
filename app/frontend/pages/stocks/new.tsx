import { Head, Link, useForm } from '@inertiajs/react'
import { Button, Group, NativeSelect, NumberInput, Paper, Stack, Title } from '@mantine/core'

type Option = { id: number; label: string }

export default function StockNew({
  stock,
  products,
  shelves,
}: {
  stock: { product_id: string; shelf_id: string; quantity: number }
  products: Option[]
  shelves: Option[]
}) {
  const { data, setData, post, processing, errors } = useForm(stock)

  return (
    <div>
      <Head title="在庫登録" />
      <Title order={2} mb="lg">
        在庫登録
      </Title>
      <Paper
        component="form"
        onSubmit={(e: React.FormEvent) => {
          e.preventDefault()
          post('/stocks')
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
            onChange={(e) => setData('product_id', e.target.value)}
            data={[
              { value: '', label: '選択してください' },
              ...products.map((p) => ({ value: String(p.id), label: p.label })),
            ]}
            error={errors.product_id}
          />
          <NativeSelect
            label="棚"
            value={data.shelf_id}
            onChange={(e) => setData('shelf_id', e.target.value)}
            data={[
              { value: '', label: '選択してください' },
              ...shelves.map((s) => ({ value: String(s.id), label: s.label })),
            ]}
            error={errors.shelf_id}
          />
          <NumberInput
            label="数量"
            min={0}
            step={1}
            value={data.quantity}
            onChange={(value) => setData('quantity', Number(value))}
            error={errors.quantity}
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
