import {
  Box,
  Button,
  Checkbox,
  FileInput,
  Group,
  Image,
  NativeSelect,
  NumberInput,
  Paper,
  Stack,
  Text,
  TextInput,
} from '@mantine/core'
import { ImageOff, Plus, Trash2 } from 'lucide-react'
import FormActions from '../../components/FormActions'
import FormPaper from '../../components/FormPaper'
import { errText } from '../../lib/format'
import { selectOptions } from '../../lib/selectOptions'
import type { LabeledOption, ValueOption } from '../../types'

export type ProductRegistryForm = {
  id?: number
  category: string
  weight_grams: number | string
  packing_type: string
  mail_delivery: boolean
  cool_delivery: boolean
  fragile: boolean
  hazardous: boolean
  volume_rate: number | string
  low_stock_threshold: number | string
  default_supplier_id: number | string
  coupon: boolean
}

export type ProductVariantForm = {
  id?: number
  sales_code: string
  sku: string
  color: string | null
  size: string | null
  price: number | string
  tax_rate: number
  image_url: string | null
  image: File | null
  remove_image: boolean
  units_per_box?: number | null
  _destroy?: boolean
  product_registry_attributes: ProductRegistryForm
}

export type ProductFormData = {
  id?: number
  code: string
  name: string
  product_plan_id: number | string
  product_variants_attributes: ProductVariantForm[]
}

type FormErrors = Record<string, string | string[] | undefined>

// プレゼンテーションコンポーネント: 商品（名称のみ）と、色×サイズごとの
// 商品特性・商品戸籍（SKU単位属性）を繰り返し入力として描画する。
// 1箱あたり個数はサーバー計算済みの保存値だけを表示し、フロントでは計算しない。
export default function ProductFormView({
  data,
  errors,
  processing,
  packingTypes,
  taxRates,
  suppliers,
  productPlans,
  blankVariant,
  imageAccept,
  boxCapacity,
  imagePreviewUrls,
  submitLabel,
  codeReadOnly,
  onFieldChange,
  onVariantsChange,
  onSubmit,
}: {
  data: ProductFormData
  errors: FormErrors
  processing: boolean
  packingTypes: ValueOption[]
  taxRates: ValueOption<number>[]
  suppliers: LabeledOption[]
  productPlans: LabeledOption[]
  blankVariant: ProductVariantForm
  imageAccept: string
  boxCapacity: number
  imagePreviewUrls: (string | null)[]
  submitLabel: string
  codeReadOnly?: boolean
  onFieldChange: (field: keyof ProductFormData, value: string) => void
  onVariantsChange: (variants: ProductVariantForm[]) => void
  onSubmit: () => void
}) {
  const variants = data.product_variants_attributes

  const updateVariant = (index: number, patch: Partial<ProductVariantForm>) => {
    onVariantsChange(
      variants.map((variant, i) => (i === index ? { ...variant, ...patch } : variant)),
    )
  }

  const updateRegistry = (index: number, patch: Partial<ProductRegistryForm>) => {
    const variant = variants[index]
    updateVariant(index, {
      product_registry_attributes: { ...variant.product_registry_attributes, ...patch },
    })
  }

  const removeVariant = (index: number) => {
    const variant = variants[index]
    if (variant.id) updateVariant(index, { _destroy: true })
    else onVariantsChange(variants.filter((_, i) => i !== index))
  }

  const variantError = (field: string) => errText(errors[`product_variants.${field}`])
  const registryError = (field: string) =>
    errText(errors[`product_variants.product_registry.${field}`])

  return (
    <FormPaper onSubmit={onSubmit} maw={760}>
      <Stack>
        <TextInput
          label="商品コード"
          value={data.code}
          readOnly={codeReadOnly}
          onChange={(e) => onFieldChange('code', e.target.value)}
          error={errText(errors.code)}
        />
        <TextInput
          label="商品名"
          value={data.name}
          onChange={(e) => onFieldChange('name', e.target.value)}
          error={errText(errors.name)}
        />
        <NativeSelect
          label="商品企画"
          description="販売期間外の企画の商品は注文登録できません（未設定は常時販売可）"
          value={data.product_plan_id}
          onChange={(e) => onFieldChange('product_plan_id', e.target.value)}
          data={selectOptions(productPlans, '未設定')}
          error={errText(errors.product_plan_id)}
        />
        {errText(errors.product_variants) && (
          <Text size="xs" c="red">
            {errText(errors.product_variants)}
          </Text>
        )}
        {errText(errors.base) && (
          <Text size="xs" c="red">
            {errText(errors.base)}
          </Text>
        )}

        {variants.map((variant, index) => {
          if (variant._destroy) return null
          const registry = variant.product_registry_attributes
          const previewUrl = imagePreviewUrls[index] ?? variant.image_url
          return (
            <Paper key={variant.id ?? `new-${index}`} withBorder radius="md" p="md">
              <Stack>
                <Group justify="space-between">
                  <Text fw={600}>商品特性・商品戸籍 {index + 1}</Text>
                  <Button
                    variant="subtle"
                    color="red"
                    size="xs"
                    leftSection={<Trash2 size={14} />}
                    onClick={() => removeVariant(index)}
                  >
                    この特性を削除
                  </Button>
                </Group>
                <TextInput
                  label="販売用商品CD"
                  description="注文登録で使うコードです（色×サイズごとに1件）"
                  value={variant.sales_code}
                  onChange={(e) => updateVariant(index, { sales_code: e.target.value })}
                  error={variantError('sales_code')}
                />
                <TextInput
                  label="SKU"
                  description="在庫・入庫・発注で使うコードです"
                  value={variant.sku}
                  onChange={(e) => updateVariant(index, { sku: e.target.value })}
                  error={variantError('sku')}
                />
                <Group grow align="flex-start">
                  <TextInput
                    label="色"
                    value={variant.color ?? ''}
                    onChange={(e) => updateVariant(index, { color: e.target.value })}
                    error={variantError('color')}
                  />
                  <TextInput
                    label="サイズ"
                    value={variant.size ?? ''}
                    onChange={(e) => updateVariant(index, { size: e.target.value })}
                    error={variantError('size')}
                  />
                </Group>
                <NumberInput
                  label="販売金額（税抜・円）"
                  description="注文登録時に単価として注文明細へ写されます。未設定の場合は空欄です"
                  min={0}
                  step={1}
                  value={variant.price === '' ? '' : Number(variant.price)}
                  onChange={(value) =>
                    updateVariant(index, { price: value === '' ? '' : Number(value) })
                  }
                  error={variantError('price')}
                />
                <NativeSelect
                  label="消費税率"
                  value={String(variant.tax_rate)}
                  onChange={(e) => updateVariant(index, { tax_rate: Number(e.target.value) })}
                  data={taxRates.map((rate) => ({
                    value: String(rate.value),
                    label: rate.label,
                  }))}
                  error={variantError('tax_rate')}
                />
                <TextInput
                  label="カテゴリ"
                  value={registry.category}
                  onChange={(e) => updateRegistry(index, { category: e.target.value })}
                  error={registryError('category')}
                />
                <NumberInput
                  label="重量（g）"
                  min={1}
                  step={1}
                  value={registry.weight_grams === '' ? '' : Number(registry.weight_grams)}
                  onChange={(value) =>
                    updateRegistry(index, { weight_grams: value === '' ? '' : Number(value) })
                  }
                  error={registryError('weight_grams')}
                />
                <NativeSelect
                  label="梱包区分"
                  value={registry.packing_type}
                  onChange={(e) => updateRegistry(index, { packing_type: e.target.value })}
                  data={packingTypes}
                  error={registryError('packing_type')}
                />
                <NumberInput
                  label={`容積率（箱の容量${boxCapacity}に対する1個の割合、1〜${boxCapacity}）`}
                  description={
                    variant.units_per_box
                      ? `保存済みの容積率では1箱に${variant.units_per_box}個まで入ります`
                      : '未設定の場合は空欄'
                  }
                  min={1}
                  max={boxCapacity}
                  step={1}
                  value={registry.volume_rate === '' ? '' : Number(registry.volume_rate)}
                  onChange={(value) =>
                    updateRegistry(index, { volume_rate: value === '' ? '' : Number(value) })
                  }
                  error={registryError('volume_rate')}
                />
                <NumberInput
                  label="在庫下限数"
                  description="SKU単位です。未設定の場合は空欄。全倉庫の未引当数がこの数を下回るとアラートを表示します"
                  min={0}
                  step={1}
                  value={
                    registry.low_stock_threshold === '' ? '' : Number(registry.low_stock_threshold)
                  }
                  onChange={(value) =>
                    updateRegistry(index, {
                      low_stock_threshold: value === '' ? '' : Number(value),
                    })
                  }
                  error={registryError('low_stock_threshold')}
                />
                <NativeSelect
                  label="既定仕入先"
                  description="発注時にSKUを選ぶと発注先へ自動補完されます（未設定でも可）"
                  value={registry.default_supplier_id}
                  onChange={(e) => updateRegistry(index, { default_supplier_id: e.target.value })}
                  data={selectOptions(suppliers, '未設定')}
                  error={registryError('default_supplier_id')}
                />
                <Stack gap="xs">
                  <Text size="sm" fw={500}>
                    商品画像
                  </Text>
                  {previewUrl ? (
                    <Image
                      src={previewUrl}
                      alt="商品画像"
                      maw={320}
                      mah={320}
                      fit="contain"
                      radius="md"
                    />
                  ) : (
                    <Box
                      w={160}
                      h={120}
                      style={{
                        display: 'flex',
                        flexDirection: 'column',
                        alignItems: 'center',
                        justifyContent: 'center',
                        gap: 4,
                        border: '1px dashed var(--mantine-color-gray-4)',
                        borderRadius: 'var(--mantine-radius-md)',
                        color: 'var(--mantine-color-dimmed)',
                      }}
                    >
                      <ImageOff size={24} />
                      <Text size="xs">画像なし</Text>
                    </Box>
                  )}
                  <FileInput
                    label="画像をアップロード"
                    description="PNG / JPEG / GIF / WebP、5MBまで。特性ごとに1枚だけ登録できます"
                    accept={imageAccept}
                    value={variant.image}
                    onChange={(file) => updateVariant(index, { image: file })}
                    error={variantError('image')}
                    clearable
                  />
                  {variant.image_url && !variant.image && (
                    <Checkbox
                      label="画像を削除する"
                      checked={variant.remove_image}
                      onChange={(e) =>
                        updateVariant(index, { remove_image: e.currentTarget.checked })
                      }
                    />
                  )}
                </Stack>
                <Checkbox
                  label="クーポン対象"
                  description="この販売用商品CDにクーポンを紐付けできます"
                  checked={registry.coupon}
                  onChange={(e) => updateRegistry(index, { coupon: e.currentTarget.checked })}
                  error={registryError('coupon')}
                />
                <Checkbox
                  label="メール便対応"
                  checked={registry.mail_delivery}
                  onChange={(e) =>
                    updateRegistry(index, { mail_delivery: e.currentTarget.checked })
                  }
                />
                <Checkbox
                  label="クール便が必要"
                  description="メール便対応とは同時に設定できません"
                  checked={registry.cool_delivery}
                  onChange={(e) =>
                    updateRegistry(index, { cool_delivery: e.currentTarget.checked })
                  }
                  error={registryError('cool_delivery')}
                />
                <Checkbox
                  label="割れ物"
                  description="伝票に「割れ物」と表示します（同梱ルールには影響しません）"
                  checked={registry.fragile}
                  onChange={(e) => updateRegistry(index, { fragile: e.currentTarget.checked })}
                />
                <Checkbox
                  label="危険物"
                  description="通常品と同梱せず、危険物同士だけで箱を作ります。伝票にも表示します"
                  checked={registry.hazardous}
                  onChange={(e) => updateRegistry(index, { hazardous: e.currentTarget.checked })}
                />
              </Stack>
            </Paper>
          )
        })}

        <Group>
          <Button
            variant="light"
            leftSection={<Plus size={14} />}
            onClick={() =>
              onVariantsChange([
                ...variants,
                {
                  ...blankVariant,
                  product_registry_attributes: { ...blankVariant.product_registry_attributes },
                },
              ])
            }
          >
            商品特性を追加
          </Button>
        </Group>
        <Text size="xs" c="dimmed">
          メール便・クール便は商品戸籍での記録用フラグです
        </Text>
        <FormActions submitLabel={submitLabel} processing={processing} backHref="/products" />
      </Stack>
    </FormPaper>
  )
}
