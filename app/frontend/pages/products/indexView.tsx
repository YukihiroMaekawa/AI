import { Link } from '@inertiajs/react'
import { ScrollableTable } from '../../components/ui'
import PageTitle from '../../components/PageTitle'
import { Badge, Button, Group, Paper, Stack, Table, Text } from '@mantine/core'
import { Download, Plus, Upload } from 'lucide-react'
import type { Pagination, ScreenPermissions } from '../../types'
import Pager from '../../components/Pager'
import ProductSearchView from './index/ProductSearchView'
import ProductVariantSummaryView from './index/ProductVariantSummaryView'
import type { Product, ProductFilters } from './index/types'

export type { Product, ProductFilters, ProductVariant } from './index/types'

// プレゼンテーションコンポーネント: props とコールバックだけで描画し、状態や通信は持たない。
// 検索条件は index/ProductSearchView、特性サマリーは index/ProductVariantSummaryView。
export default function ProductsIndexView({
  permissions,
  exportHref,
  products,
  pagination,
  filters,
  form,
  onFormChange,
  onSearch,
  onDelete,
  onPageChange,
}: {
  permissions: ScreenPermissions
  exportHref: string
  products: Product[]
  pagination: Pagination
  filters: ProductFilters
  form: ProductFilters
  onFormChange: (form: ProductFilters) => void
  onSearch: () => void
  onDelete: (product: Product) => void
  onPageChange: (page: number) => void
}) {
  const filtering =
    filters.code ||
    filters.name ||
    filters.category ||
    filters.fragile ||
    filters.hazardous ||
    filters.coupon

  return (
    <div>
      <Group justify="space-between" mb="lg">
        <PageTitle>商品マスター</PageTitle>
        <Group gap="sm">
          {permissions.create && (
            <Button
              component={Link}
              href="/products/import"
              variant="default"
              leftSection={<Upload size={16} />}
            >
              CSV取り込み
            </Button>
          )}
          <Button
            component="a"
            href={exportHref}
            variant="default"
            leftSection={<Download size={16} />}
          >
            CSVダウンロード
          </Button>
          {permissions.create && (
            <Button component={Link} href="/products/new" leftSection={<Plus size={16} />}>
              新規登録
            </Button>
          )}
        </Group>
      </Group>

      <ProductSearchView form={form} onFormChange={onFormChange} onSearch={onSearch} />

      {products.length === 0 ? (
        <Text c="dimmed">
          {filtering ? '該当する商品がありません' : '商品が登録されていません'}
        </Text>
      ) : (
        <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
          <ScrollableTable striped highlightOnHover>
            <Table.Thead>
              <Table.Tr>
                <Table.Th>商品コード</Table.Th>
                <Table.Th>商品名</Table.Th>
                <Table.Th>商品企画</Table.Th>
                <Table.Th>会場</Table.Th>
                <Table.Th>商品特性（販売用商品CD / SKU）</Table.Th>
                <Table.Th>操作</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {products.map((product) => (
                <Table.Tr key={product.id}>
                  <Table.Td>{product.code}</Table.Td>
                  <Table.Td>
                    {product.name}
                    {!product.orderable && (
                      <Badge size="xs" color="red" ml={4}>
                        販売期間外
                      </Badge>
                    )}
                  </Table.Td>
                  <Table.Td>{product.product_plan_label ?? '−'}</Table.Td>
                  <Table.Td>{product.venue_label ?? '−'}</Table.Td>
                  <Table.Td>
                    <Stack gap="sm">
                      {product.variants.map((variant) => (
                        <ProductVariantSummaryView
                          key={variant.id}
                          product={product}
                          variant={variant}
                        />
                      ))}
                    </Stack>
                  </Table.Td>
                  <Table.Td>
                    <Group gap="xs">
                      {permissions.update && (
                        <Button
                          component={Link}
                          href={`/products/${product.id}/edit`}
                          size="xs"
                          variant="subtle"
                        >
                          編集
                        </Button>
                      )}
                      {permissions.destroy && (
                        <Button
                          size="xs"
                          variant="subtle"
                          color="red"
                          onClick={() => onDelete(product)}
                        >
                          削除
                        </Button>
                      )}
                    </Group>
                  </Table.Td>
                </Table.Tr>
              ))}
            </Table.Tbody>
          </ScrollableTable>
        </Paper>
      )}

      <Pager pagination={pagination} onPageChange={onPageChange} />
    </div>
  )
}
