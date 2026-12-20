import {
  Button,
  Checkbox,
  Group,
  NativeSelect,
  NumberInput,
  Paper,
  Stack,
  Text,
  TextInput,
} from '@mantine/core'
import { Trash2 } from 'lucide-react'
import { errText } from '../../../lib/format'
import type { LabeledOption, ValueOption } from '../../../types'
import HandlingFieldsView from './HandlingFieldsView'
import RegistryFieldsView from './RegistryFieldsView'
import VariantImageFieldView from './VariantImageFieldView'
import type { FormErrors, ProductRegistryForm, ProductVariantForm } from './types'

// プレゼンテーションコンポーネント: 商品特性1件（販売用商品CD・SKU・
// 色・サイズ・販売金額）と、その商品戸籍・画像の入力カードを描画する。
// ネスト状態の更新・削除はコンテナ側のコールバックに委ねる。
export default function VariantFieldsView({
  variant,
  index,
  ticketIssuanceMethod,
  errors,
  packingTypes,
  packagingSizes,
  taxRates,
  suppliers,
  imageAccept,
  boxCapacity,
  previewUrl,
  onVariantChange,
  onRemoveVariant,
}: {
  variant: ProductVariantForm
  index: number
  ticketIssuanceMethod: string | null
  errors: FormErrors
  packingTypes: ValueOption[]
  packagingSizes: ValueOption[]
  taxRates: ValueOption<number>[]
  suppliers: LabeledOption[]
  imageAccept: string
  boxCapacity: number
  previewUrl: string | null
  onVariantChange: (patch: Partial<ProductVariantForm>) => void
  onRemoveVariant: () => void
}) {
  const registry = variant.product_registry_attributes

  const onRegistryChange = (patch: Partial<ProductRegistryForm>) => {
    onVariantChange({
      product_registry_attributes: { ...registry, ...patch },
    })
  }

  const variantError = (field: string) => errText(errors[`product_variants.${field}`])

  return (
    <Paper withBorder radius="md" p="md">
      <Stack>
        <Group justify="space-between">
          <Text fw={600}>商品特性・商品戸籍 {index + 1}</Text>
          <Button
            variant="subtle"
            color="red"
            size="xs"
            leftSection={<Trash2 size={14} />}
            onClick={onRemoveVariant}
          >
            この特性を削除
          </Button>
        </Group>
        <TextInput
          label="販売用商品CD"
          description="注文登録で使うコードです（色×サイズごとに1件）"
          value={variant.sales_code}
          onChange={(e) => onVariantChange({ sales_code: e.target.value })}
          error={variantError('sales_code')}
        />
        <TextInput
          label="SKU"
          description="在庫・入庫・発注で使うコードです"
          value={variant.sku}
          onChange={(e) => onVariantChange({ sku: e.target.value })}
          error={variantError('sku')}
        />
        <Checkbox
          label={ticketIssuanceMethod ? '在庫管理対象外のチケット' : 'アーティストチケットフラグ'}
          checked={registry.artist_ticket}
          onChange={(e) => onRegistryChange({ artist_ticket: e.currentTarget.checked })}
          error={variantError('product_registry.artist_ticket')}
        />
        {ticketIssuanceMethod || registry.artist_ticket ? (
          <TextInput
            label="チケット種別"
            description="例: S席、A席、スタンディング"
            value={variant.ticket_type}
            onChange={(e) => onVariantChange({ ticket_type: e.target.value })}
            error={variantError('ticket_type')}
          />
        ) : (
          <Group grow align="flex-start">
            <TextInput
              label="色"
              value={variant.color ?? ''}
              onChange={(e) => onVariantChange({ color: e.target.value })}
              error={variantError('color')}
            />
            <TextInput
              label="サイズ"
              value={variant.size ?? ''}
              onChange={(e) => onVariantChange({ size: e.target.value })}
              error={variantError('size')}
            />
          </Group>
        )}
        <NumberInput
          label="販売金額（税抜・円）"
          description="注文登録時に単価として注文明細へ写されます。未設定の場合は空欄です"
          min={0}
          step={1}
          value={variant.price === '' ? '' : Number(variant.price)}
          onChange={(value) => onVariantChange({ price: value === '' ? '' : Number(value) })}
          error={variantError('price')}
        />
        <NativeSelect
          label="消費税率"
          value={String(variant.tax_rate)}
          onChange={(e) => onVariantChange({ tax_rate: Number(e.target.value) })}
          data={taxRates.map((rate) => ({
            value: String(rate.value),
            label: rate.label,
          }))}
          error={variantError('tax_rate')}
        />
        {!registry.artist_ticket && (
          <RegistryFieldsView
            registry={registry}
            unitsPerBox={variant.units_per_box}
            errors={errors}
            packingTypes={packingTypes}
            packagingSizes={packagingSizes}
            suppliers={suppliers}
            boxCapacity={boxCapacity}
            onRegistryChange={onRegistryChange}
          />
        )}
        <VariantImageFieldView
          variant={variant}
          previewUrl={previewUrl}
          errors={errors}
          imageAccept={imageAccept}
          onVariantChange={onVariantChange}
        />
        <HandlingFieldsView
          registry={registry}
          errors={errors}
          onRegistryChange={onRegistryChange}
        />
      </Stack>
    </Paper>
  )
}
