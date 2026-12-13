import { Link } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import { Button, Group, NumberInput, Stack, Text } from '@mantine/core'
import { DateInput } from '@mantine/dates'
import FormPaper from '../../components/FormPaper'
import { errText } from '../../lib/format'

// プレゼンテーションコンポーネント: 値とコールバックだけで描画し、送信処理は持たない
export default function StockEditView({
  stock,
  quantity,
  expiryDate,
  error,
  expiryError,
  processing,
  onQuantityChange,
  onExpiryDateChange,
  onSubmit,
}: {
  stock: {
    id: number
    product_label: string
    shelf_label: string
    lot_number: string
    expiry_date: string
    quantity: number
    allocated_quantity: number
    expired_quantity: number
  }
  quantity: number
  expiryDate: string
  error?: string | string[]
  expiryError?: string | string[]
  processing: boolean
  onQuantityChange: (value: number) => void
  onExpiryDateChange: (value: string) => void
  onSubmit: () => void
}) {
  return (
    <div>
      <PageTitle mb="lg">在庫数量編集</PageTitle>
      <FormPaper onSubmit={onSubmit} maw={600}>
        <Stack>
          <Text>{stock.product_label}</Text>
          <Text c="dimmed" size="sm">
            {stock.shelf_label}
          </Text>
          <Text c="dimmed" size="sm">
            ロット {stock.lot_number}
            {stock.expired_quantity > 0 ? `（期限切れ ${stock.expired_quantity} 個）` : ''}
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
          <DateInput
            label="賞味期限（任意）"
            valueFormat="YYYY-MM-DD"
            value={expiryDate || null}
            onChange={(value) => onExpiryDateChange(value ?? '')}
            error={errText(expiryError)}
            clearable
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
      </FormPaper>
    </div>
  )
}
