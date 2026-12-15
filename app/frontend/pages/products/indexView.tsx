import { Link } from '@inertiajs/react'
import { ScrollableTable } from '../../components/ui'
import PageTitle from '../../components/PageTitle'
import {
  Badge,
  Box,
  Button,
  Checkbox,
  Group,
  Image,
  Paper,
  Table,
  Text,
  TextInput,
} from '@mantine/core'
import { ImageOff, Plus } from 'lucide-react'
import HandlingBadges from '../../components/HandlingBadges'
import type { HandlingBadge, ScreenPermissions } from '../../types'
import Pager from '../../components/Pager'
import { formatNumber } from '../../lib/format'
import SearchPanel from '../../components/SearchPanel'
import type { Pagination } from '../../types'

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
  fragile: boolean
  hazardous: boolean
  handling_badges: HandlingBadge[]
  volume_rate: number | null
  price: number | null
  tax_rate: number
  default_supplier_label: string | null
  units_per_box: number | null
  coupon: boolean
  image_url: string | null
  product_plan_label: string | null
  sales_code: string
  color: string | null
  size: string | null
  orderable: boolean
}

export type ProductFilters = {
  code: string
  name: string
  category: string
  fragile: string
  hazardous: string
}

// プレゼンテーションコンポーネント: props とコールバックだけで描画し、状態や通信は持たない
export default function ProductsIndexView({
  permissions,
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
        <PageTitle>商品マスター</PageTitle>
        {permissions.create && (
          <Button component={Link} href="/products/new" leftSection={<Plus size={16} />}>
            新規登録
          </Button>
        )}
      </Group>

      <SearchPanel onSearch={onSearch}>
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
        <Checkbox
          label="割れ物のみ"
          checked={form.fragile === '1'}
          onChange={(e) => onFormChange({ ...form, fragile: e.currentTarget.checked ? '1' : '' })}
        />
        <Checkbox
          label="危険物のみ"
          checked={form.hazardous === '1'}
          onChange={(e) => onFormChange({ ...form, hazardous: e.currentTarget.checked ? '1' : '' })}
        />
      </SearchPanel>

      {products.length === 0 ? (
        <Text c="dimmed">
          {filters.code || filters.name || filters.category || filters.fragile || filters.hazardous
            ? '該当する商品がありません'
            : '商品が登録されていません'}
        </Text>
      ) : (
        <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
          <ScrollableTable striped highlightOnHover>
            <Table.Thead>
              <Table.Tr>
                <Table.Th>画像</Table.Th>
                <Table.Th>商品コード</Table.Th>
                <Table.Th>商品名</Table.Th>
                <Table.Th>商品企画</Table.Th>
                <Table.Th>色・サイズ</Table.Th>
                <Table.Th>カテゴリ</Table.Th>
                <Table.Th>重量（g）</Table.Th>
                <Table.Th>梱包区分</Table.Th>
                <Table.Th>容積率</Table.Th>
                <Table.Th>価格（税抜）</Table.Th>
                <Table.Th>配送</Table.Th>
                <Table.Th>取扱</Table.Th>
                <Table.Th>既定仕入先</Table.Th>
                <Table.Th>操作</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {products.map((product) => (
                <Table.Tr key={product.id}>
                  <Table.Td>
                    {product.image_url ? (
                      <Image
                        src={product.image_url}
                        alt={`${product.name}の画像`}
                        w={48}
                        h={48}
                        fit="cover"
                        radius="sm"
                      />
                    ) : (
                      <Box
                        w={48}
                        h={48}
                        style={{
                          display: 'flex',
                          alignItems: 'center',
                          justifyContent: 'center',
                          border: '1px dashed var(--mantine-color-gray-4)',
                          borderRadius: 'var(--mantine-radius-sm)',
                          color: 'var(--mantine-color-dimmed)',
                        }}
                      >
                        <ImageOff size={18} />
                      </Box>
                    )}
                  </Table.Td>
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
                  <Table.Td>
                    {[product.color, product.size].filter(Boolean).join(' / ') || '−'}
                  </Table.Td>
                  <Table.Td>{product.category}</Table.Td>
                  <Table.Td>{product.weight_grams}</Table.Td>
                  <Table.Td>{product.packing_label}</Table.Td>
                  <Table.Td>
                    {product.volume_rate
                      ? `${product.volume_rate}（1箱${product.units_per_box}個まで）`
                      : '−'}
                  </Table.Td>
                  <Table.Td>
                    {product.price === null
                      ? '未設定'
                      : `${formatNumber(product.price)}円（${product.tax_rate}%）`}
                  </Table.Td>
                  <Table.Td>
                    <Group gap={4}>
                      {product.coupon && (
                        <Badge size="xs" color="grape">
                          クーポン
                        </Badge>
                      )}
                      {product.mail_delivery && <Badge size="xs">メール便</Badge>}
                      {product.cool_delivery && (
                        <Badge size="xs" color="cyan">
                          クール便
                        </Badge>
                      )}
                      {!product.coupon && !product.mail_delivery && !product.cool_delivery && '−'}
                    </Group>
                  </Table.Td>
                  <Table.Td>
                    {product.handling_badges.length > 0 ? (
                      <HandlingBadges badges={product.handling_badges} />
                    ) : (
                      '−'
                    )}
                  </Table.Td>
                  <Table.Td>{product.default_supplier_label ?? '−'}</Table.Td>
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
