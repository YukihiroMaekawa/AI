import { Link } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import { Button, Group, NativeSelect, NumberInput, Stack } from '@mantine/core'
import { DateInput } from '@mantine/dates'
import FormPaper from '../../components/FormPaper'
import { errText } from '../../lib/format'
import { selectOptions } from '../../lib/selectOptions'
import type { LabeledOption } from '../../types'

export type StockFormData = {
  product_variant_id: string
  shelf_id: string
  quantity: number
  expiry_date: string
}
export type StockOption = LabeledOption

// プレゼンテーションコンポーネント: 値とコールバックだけで描画し、送信処理は持たない
export default function StockNewView({
  data,
  errors,
  processing,
  productVariants,
  shelves,
  onFieldChange,
  onSubmit,
}: {
  data: StockFormData
  errors: Partial<Record<keyof StockFormData, string | string[]>>
  processing: boolean
  productVariants: StockOption[]
  shelves: StockOption[]
  onFieldChange: (field: keyof StockFormData, value: string | number) => void
  onSubmit: () => void
}) {
  return (
    <div>
      <PageTitle mb="lg">在庫登録</PageTitle>
      <FormPaper onSubmit={onSubmit} maw={600}>
        <Stack>
          <NativeSelect
            label="SKU"
            value={data.product_variant_id}
            onChange={(e) => onFieldChange('product_variant_id', e.target.value)}
            data={selectOptions(productVariants, '選択してください')}
            error={errText(errors.product_variant_id)}
          />
          <NativeSelect
            label="棚"
            value={data.shelf_id}
            onChange={(e) => onFieldChange('shelf_id', e.target.value)}
            data={selectOptions(shelves, '選択してください')}
            error={errText(errors.shelf_id)}
          />
          <NumberInput
            label="数量"
            min={0}
            step={1}
            value={data.quantity}
            onChange={(value) => onFieldChange('quantity', Number(value))}
            error={errText(errors.quantity)}
          />
          <DateInput
            label="賞味期限（任意）"
            valueFormat="YYYY-MM-DD"
            value={data.expiry_date || null}
            onChange={(value) => onFieldChange('expiry_date', value ?? '')}
            error={errText(errors.expiry_date)}
            description="ロット番号は登録時に自動で振られます。同じSKU・棚・賞味期限の在庫がある場合はそのロットへ合算されます"
            clearable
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
      </FormPaper>
    </div>
  )
}
