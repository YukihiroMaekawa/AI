import { Button, Group, NativeSelect, Stack, Text, TextInput } from '@mantine/core'
import { Plus } from 'lucide-react'
import FormActions from '../../components/FormActions'
import FormPaper from '../../components/FormPaper'
import { errText } from '../../lib/format'
import { selectOptions } from '../../lib/selectOptions'
import type { LabeledOption, ValueOption } from '../../types'
import VariantFieldsView from './form/VariantFieldsView'
import type {
  FormErrors,
  ProductFormData,
  ProductPlanOption,
  ProductVariantForm,
} from './form/types'

export type { ProductFormData, ProductRegistryForm, ProductVariantForm } from './form/types'

// プレゼンテーションコンポーネント: 商品（名称のみ）と、色×サイズごとの
// 商品特性・商品戸籍（SKU単位属性）の繰り返し入力を描画する。
// 特性1件分の入力カードは form/VariantFieldsView、ネスト状態の
// 更新・追加・削除はコンテナ側（useNestedItems）が持つ。
export default function ProductFormView({
  data,
  errors,
  processing,
  packingTypes,
  packagingSizes,
  taxRates,
  suppliers,
  productPlans,
  venues,
  imageAccept,
  boxCapacity,
  imagePreviewUrls,
  submitLabel,
  codeReadOnly,
  onFieldChange,
  onVariantChange,
  onAddVariant,
  onRemoveVariant,
  onSubmit,
}: {
  data: ProductFormData
  errors: FormErrors
  processing: boolean
  packingTypes: ValueOption[]
  packagingSizes: ValueOption[]
  taxRates: ValueOption<number>[]
  suppliers: LabeledOption[]
  productPlans: ProductPlanOption[]
  venues: LabeledOption[]
  imageAccept: string
  boxCapacity: number
  imagePreviewUrls: (string | null)[]
  submitLabel: string
  codeReadOnly?: boolean
  onFieldChange: (field: keyof ProductFormData, value: string) => void
  onVariantChange: (index: number, patch: Partial<ProductVariantForm>) => void
  onAddVariant: () => void
  onRemoveVariant: (index: number) => void
  onSubmit: () => void
}) {
  const selectedPlan = productPlans.find((plan) => String(plan.id) === String(data.product_plan_id))
  const ticketIssuanceMethod =
    selectedPlan?.sales_type === 'ticket' ? selectedPlan.ticket_issuance_method : null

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
        <NativeSelect
          label="会場"
          description="チケット販売の商品には会場を指定してください"
          value={data.venue_id}
          onChange={(e) => onFieldChange('venue_id', e.target.value)}
          data={selectOptions(venues, '未設定')}
          error={errText(errors.venue_id)}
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

        {data.product_variants_attributes.map((variant, index) => {
          if (variant._destroy) return null
          return (
            <VariantFieldsView
              key={variant.id ?? `new-${index}`}
              variant={variant}
              index={index}
              ticketIssuanceMethod={ticketIssuanceMethod}
              errors={errors}
              packingTypes={packingTypes}
              packagingSizes={packagingSizes}
              taxRates={taxRates}
              suppliers={suppliers}
              imageAccept={imageAccept}
              boxCapacity={boxCapacity}
              previewUrl={imagePreviewUrls[index] ?? variant.image_url}
              onVariantChange={(patch) => onVariantChange(index, patch)}
              onRemoveVariant={() => onRemoveVariant(index)}
            />
          )
        })}

        <Group>
          <Button variant="light" leftSection={<Plus size={14} />} onClick={onAddVariant}>
            商品特性を追加
          </Button>
        </Group>
        <Text size="xs" c="dimmed">
          {ticketIssuanceMethod === 'paper'
            ? '紙チケットは在庫登録後、通常の引当・箱割り・出庫フローで郵送します'
            : 'QRコード・コンビニ発券のチケットは在庫・入庫・発注・引当・箱割りの対象外です'}
        </Text>
        <FormActions submitLabel={submitLabel} processing={processing} backHref="/products" />
      </Stack>
    </FormPaper>
  )
}
