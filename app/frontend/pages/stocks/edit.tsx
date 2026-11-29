import { Head, Link, useForm } from '@inertiajs/react'
import { Button, Group, NumberInput, Paper, Stack, Text, Title } from '@mantine/core'

export default function StockEdit({
  stock,
}: {
  stock: { id: number; product_label: string; shelf_label: string; quantity: number }
}) {
  const { data, setData, patch, processing, errors } = useForm({ quantity: stock.quantity })

  return (
    <div>
      <Head title="在庫数量編集" />
      <Title order={2} mb="lg">
        在庫数量編集
      </Title>
      <Paper
        component="form"
        onSubmit={(e: React.FormEvent) => {
          e.preventDefault()
          patch(`/stocks/${stock.id}`)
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
            value={data.quantity}
            onChange={(value) => setData('quantity', Number(value))}
            error={errors.quantity}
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
