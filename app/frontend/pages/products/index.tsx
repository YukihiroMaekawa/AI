import { Head, Link, router } from '@inertiajs/react'
import { useState } from 'react'
import { Button, Group, Paper, Table, Text, TextInput, Title } from '@mantine/core'
import { Plus, Search } from 'lucide-react'

type Product = {
  id: number
  code: string
  name: string
  category: string
  weight_grams: number
  packing_type: string
  packing_label: string
}

type Filters = { code: string; name: string; category: string }
type Pagination = { page: number; total_pages: number; total_count: number }

export default function ProductsIndex({
  products,
  pagination,
  filters,
}: {
  products: Product[]
  pagination: Pagination
  filters: Filters
}) {
  const [form, setForm] = useState<Filters>(filters)

  const search = (e: React.FormEvent) => {
    e.preventDefault()
    router.get('/products', { ...form }, { preserveState: true })
  }

  const movePage = (page: number) => {
    router.get('/products', { ...filters, page }, { preserveState: true })
  }

  const destroy = (product: Product) => {
    if (window.confirm(`商品「${product.name}」を削除しますか？`)) {
      router.delete(`/products/${product.id}`)
    }
  }

  return (
    <div>
      <Head title="商品マスター" />
      <Group justify="space-between" mb="lg">
        <Title order={2}>商品マスター</Title>
        <Button component={Link} href="/products/new" leftSection={<Plus size={16} />}>
          新規登録
        </Button>
      </Group>

      <Paper component="form" onSubmit={search} withBorder p="md" mb="lg" radius="md">
        <Group align="flex-end">
          <TextInput
            label="商品コード"
            value={form.code}
            onChange={(e) => setForm({ ...form, code: e.target.value })}
          />
          <TextInput
            label="商品名"
            value={form.name}
            onChange={(e) => setForm({ ...form, name: e.target.value })}
          />
          <TextInput
            label="カテゴリ"
            value={form.category}
            onChange={(e) => setForm({ ...form, category: e.target.value })}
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
                    <Group gap="xs">
                      <Button
                        component={Link}
                        href={`/products/${product.id}/edit`}
                        size="xs"
                        variant="subtle"
                      >
                        編集
                      </Button>
                      <Button size="xs" variant="subtle" color="red" onClick={() => destroy(product)}>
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
          onClick={() => movePage(pagination.page - 1)}
        >
          前へ
        </Button>
        <Button
          size="xs"
          variant="subtle"
          disabled={pagination.page >= pagination.total_pages}
          onClick={() => movePage(pagination.page + 1)}
        >
          次へ
        </Button>
      </Group>
    </div>
  )
}
