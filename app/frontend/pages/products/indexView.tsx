import { Link } from '@inertiajs/react'
import { Badge, Button, Group, Paper, Table, Text, TextInput, Title } from '@mantine/core'
import { Plus, Search } from 'lucide-react'

export type Product = {
  id: number
  code: string
  name: string
  category: string
  weight_grams: number
  packing_type: string
  packing_label: string
  mail_delivery: boolean
  cool_delivery: boolean
  volume_rate: number | null
  units_per_box: number | null
}

export type ProductFilters = { code: string; name: string; category: string }
export type Pagination = { page: number; total_pages: number; total_count: number }

// プレゼンテーションコンポーネント: props とコールバックだけで描画し、状態や通信は持たない
export default function ProductsIndexView({
  products,
  pagination,
  filters,
  form,
  onFormChange,
  onSearch,
  onDelete,
  onPageChange,
}: {
  products: Product[]
  pagination: Pagination
  filters: ProductFilters
  form: ProductFilters
  onFormChange: (form: ProductFilters) => void
  onSearch: () => void
  onDelete: (product: Product) => void
  onPageChange: (page: number) => void
}) {
  return (
    <div>
      <Group justify="space-between" mb="lg">
        <Title order={2}>商品マスター</Title>
        <Button component={Link} href="/products/new" leftSection={<Plus size={16} />}>
          新規登録
        </Button>
      </Group>

      <Paper
        component="form"
        onSubmit={(e: React.FormEvent) => {
          e.preventDefault()
          onSearch()
        }}
        withBorder
        p="md"
        mb="lg"
        radius="md"
      >
        <Group align="flex-end">
          <TextInput
            label="商品コード"
            value={form.code}
            onChange={(e) => onFormChange({ ...form, code: e.target.value })}
          />
          <TextInput
            label="商品名"
            value={form.name}
            onChange={(e) => onFormChange({ ...form, name: e.target.value })}
          />
          <TextInput
            label="カテゴリ"
            value={form.category}
            onChange={(e) => onFormChange({ ...form, category: e.target.value })}
          />
          <Button type="submit" variant="default" leftSection={<Search size={16} />}>
            検索
          </Button>
        </Group>
      </Paper>

      {products.length === 0 ? (
        <Text c="dimmed">
          {filters.code || filters.name || filters.category
            ? '該当する商品がありません'
            : '商品が登録されていません'}
        </Text>
      ) : (
        <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
          <Table striped highlightOnHover>
            <Table.Thead>
              <Table.Tr>
                <Table.Th>商品コード</Table.Th>
                <Table.Th>商品名</Table.Th>
                <Table.Th>カテゴリ</Table.Th>
                <Table.Th>重量（g）</Table.Th>
                <Table.Th>梱包区分</Table.Th>
                <Table.Th>容積率</Table.Th>
                <Table.Th>配送</Table.Th>
                <Table.Th>操作</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {products.map((product) => (
                <Table.Tr key={product.id}>
                  <Table.Td>{product.code}</Table.Td>
                  <Table.Td>{product.name}</Table.Td>
                  <Table.Td>{product.category}</Table.Td>
                  <Table.Td>{product.weight_grams}</Table.Td>
                  <Table.Td>{product.packing_label}</Table.Td>
                  <Table.Td>
                    {product.volume_rate
                      ? `${product.volume_rate}（1箱${product.units_per_box}個まで）`
                      : '−'}
                  </Table.Td>
                  <Table.Td>
                    <Group gap={4}>
                      {product.mail_delivery && <Badge size="xs">メール便</Badge>}
                      {product.cool_delivery && (
                        <Badge size="xs" color="cyan">
                          クール便
                        </Badge>
                      )}
                      {!product.mail_delivery && !product.cool_delivery && '−'}
                    </Group>
                  </Table.Td>
                  <Table.Td>
                    <Group gap="xs">
                      <Button
                        component={Link}
                        href={`/products/${product.id}/edit`}
                        size="xs"
                        variant="subtle"
                      >
                        編集
                      </Button>
                      <Button size="xs" variant="subtle" color="red" onClick={() => onDelete(product)}>
                        削除
                      </Button>
                    </Group>
                  </Table.Td>
                </Table.Tr>
              ))}
            </Table.Tbody>
          </Table>
        </Paper>
      )}

      <Group mt="md" gap="sm">
        <Text size="sm" c="dimmed">
          全{pagination.total_count}件 / {pagination.page}ページ目（全{pagination.total_pages}ページ）
        </Text>
        <Button
          size="xs"
          variant="subtle"
          disabled={pagination.page <= 1}
          onClick={() => onPageChange(pagination.page - 1)}
        >
          前へ
        </Button>
        <Button
          size="xs"
          variant="subtle"
          disabled={pagination.page >= pagination.total_pages}
          onClick={() => onPageChange(pagination.page + 1)}
        >
          次へ
        </Button>
      </Group>
    </div>
  )
}
