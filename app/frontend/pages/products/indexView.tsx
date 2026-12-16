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
  Stack,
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

export type ProductVariant = {
  id: number
  sales_code: string
  sku: string
  color: string | null
  size: string | null
  price: number | null
  tax_rate: number
  category: string
  weight_grams: number
  packing_label: string
  mail_delivery: boolean
  cool_delivery: boolean
  handling_badges: HandlingBadge[]
  volume_rate: number | null
  units_per_box: number | null
  coupon: boolean
  default_supplier_label: string | null
  image_url: string | null
}

export type Product = {
  id: number
  code: string
  name: string
  product_plan_label: string | null
  orderable: boolean
  variants: ProductVariant[]
}

export type ProductFilters = {
  code: string
  name: string
  category: string
  fragile: string
  hazardous: string
  coupon: string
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
        {permissions.create && (
          <Button component={Link} href="/products/new" leftSection={<Plus size={16} />}>
            新規登録
          </Button>
        )}
      </Group>

      <SearchPanel onSearch={onSearch}>
        <TextInput
          label="商品コード・販売用商品CD・SKU"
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
        <Checkbox
          label="クーポン対象のみ"
          checked={form.coupon === '1'}
          onChange={(e) => onFormChange({ ...form, coupon: e.currentTarget.checked ? '1' : '' })}
        />
      </SearchPanel>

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
                  <Table.Td>
                    <Stack gap="sm">
                      {product.variants.map((variant) => (
                        <Group key={variant.id} align="flex-start" wrap="nowrap">
                          {variant.image_url ? (
                            <Image
                              src={variant.image_url}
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
                          <Stack gap={2}>
                            <Text size="sm">
                              {variant.sales_code} / SKU {variant.sku}
                              {[variant.color, variant.size].filter(Boolean).length > 0 &&
                                `（${[variant.color, variant.size].filter(Boolean).join(' / ')}）`}
                            </Text>
                            <Text size="xs" c="dimmed">
                              {variant.category}・{variant.weight_grams}g・{variant.packing_label}
                              {variant.volume_rate &&
                                `・容積率${variant.volume_rate}（1箱${variant.units_per_box}個まで）`}
                              ・
                              {variant.price === null
                                ? '販売金額未設定'
                                : `${formatNumber(variant.price)}円（${variant.tax_rate}%）`}
                              {variant.default_supplier_label &&
                                `・既定仕入先 ${variant.default_supplier_label}`}
                            </Text>
                            <Group gap={4}>
                              {variant.coupon && (
                                <Badge size="xs" color="grape">
                                  クーポン
                                </Badge>
                              )}
                              {variant.mail_delivery && <Badge size="xs">メール便</Badge>}
                              {variant.cool_delivery && (
                                <Badge size="xs" color="cyan">
                                  クール便
                                </Badge>
                              )}
                              <HandlingBadges badges={variant.handling_badges} />
                            </Group>
                          </Stack>
                        </Group>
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
