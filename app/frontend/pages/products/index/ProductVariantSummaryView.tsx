import { Badge, Box, Group, Image, Stack, Text } from '@mantine/core'
import { ImageOff } from 'lucide-react'
import HandlingBadges from '../../../components/HandlingBadges'
import { formatNumber } from '../../../lib/format'
import type { Product, ProductVariant } from './types'

// プレゼンテーションコンポーネント: 一覧の商品行に出す特性1件分の
// サムネイルと要約（販売用商品CD・SKU・価格・バッジ）を描画する
export default function ProductVariantSummaryView({
  product,
  variant,
}: {
  product: Product
  variant: ProductVariant
}) {
  return (
    <Group align="flex-start" wrap="nowrap">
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
          {variant.artist_ticket
            ? `（${variant.ticket_type}）`
            : [variant.color, variant.size].filter(Boolean).length > 0 &&
              `（${[variant.color, variant.size].filter(Boolean).join(' / ')}）`}
        </Text>
        <Text size="xs" c="dimmed">
          {variant.artist_ticket
            ? 'チケット販売'
            : `${variant.category}・${variant.weight_grams}g・${variant.packing_label}・梱包サイズ${variant.packaging_size}`}
          {variant.volume_rate &&
            `・容積率${variant.volume_rate}（1箱${variant.units_per_box}個まで）`}
          ・
          {variant.price === null
            ? '販売金額未設定'
            : `${formatNumber(variant.price)}円（${variant.tax_rate}%）`}
          {variant.default_supplier_label && `・既定仕入先 ${variant.default_supplier_label}`}
        </Text>
        <Group gap={4}>
          {variant.artist_ticket && (
            <Badge size="xs" color="violet">
              アーティストチケット
            </Badge>
          )}
          {variant.coupon && (
            <Badge size="xs" color="grape">
              クーポン
            </Badge>
          )}
          {variant.subscription_delivery && (
            <Badge size="xs" color="teal">
              定期配送可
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
  )
}
