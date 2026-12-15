import {
  Box,
  Checkbox,
  FileInput,
  Image,
  NativeSelect,
  NumberInput,
  Stack,
  Text,
  TextInput,
} from '@mantine/core'
import { ImageOff } from 'lucide-react'
import FormActions from '../../components/FormActions'
import FormPaper from '../../components/FormPaper'
import { errText } from '../../lib/format'
import { selectOptions } from '../../lib/selectOptions'
import type { LabeledOption, ValueOption } from '../../types'

export type ProductFormData = {
  code: string
  name: string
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
  price: number | string
  tax_rate: number
  coupon: boolean
  product_plan_id: number | string
  sales_code: string
  color: string | null
  size: string | null
  image_url: string | null
  image: File | null
  remove_image: boolean
}

type FormErrors = Partial<Record<keyof ProductFormData, string | string[]>>

// プレゼンテーションコンポーネント: 値とコールバックだけで描画し、送信処理は持たない
// 1箱あたり個数はサーバーが計算した保存済みの値（unitsPerBox）を表示するだけで、
// フロントでは計算しない
export default function ProductFormView({
  data,
  errors,
  processing,
  packingTypes,
  taxRates,
  suppliers,
  productPlans,
  unitsPerBox,
  imageAccept,
  boxCapacity,
  imagePreviewUrl,
  submitLabel,
  codeReadOnly,
  onFieldChange,
  onSubmit,
}: {
  data: ProductFormData
  errors: FormErrors
  processing: boolean
  packingTypes: ValueOption[]
  taxRates: ValueOption<number>[]
  suppliers: LabeledOption[]
  productPlans: LabeledOption[]
  unitsPerBox: number | null
  imageAccept: string
  boxCapacity: number
  imagePreviewUrl: string | null
  submitLabel: string
  codeReadOnly?: boolean
  onFieldChange: (
    field: keyof ProductFormData,
    value: string | number | boolean | File | null,
  ) => void
  onSubmit: () => void
}) {
  return (
    <FormPaper onSubmit={onSubmit} maw={600}>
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
        <TextInput
          label="販売用商品CD"
          description="商品特性の販売用コード。未入力なら商品コードと同じになります"
          value={data.sales_code}
          onChange={(e) => onFieldChange('sales_code', e.target.value)}
          error={errText(errors.sales_code)}
        />
        <TextInput
          label="色"
          value={data.color ?? ''}
          onChange={(e) => onFieldChange('color', e.target.value)}
          error={errText(errors.color)}
        />
        <TextInput
          label="サイズ"
          value={data.size ?? ''}
          onChange={(e) => onFieldChange('size', e.target.value)}
          error={errText(errors.size)}
        />
        <TextInput
          label="カテゴリ"
          value={data.category}
          onChange={(e) => onFieldChange('category', e.target.value)}
          error={errText(errors.category)}
        />
        <NumberInput
          label="重量（g）"
          min={1}
          step={1}
          value={data.weight_grams === '' ? '' : Number(data.weight_grams)}
          onChange={(value) => onFieldChange('weight_grams', value === '' ? '' : Number(value))}
          error={errText(errors.weight_grams)}
        />
        <NativeSelect
          label="梱包区分"
          value={data.packing_type}
          onChange={(e) => onFieldChange('packing_type', e.target.value)}
          data={packingTypes}
          error={errText(errors.packing_type)}
        />
        <NumberInput
          label={`容積率（箱の容量${boxCapacity}に対する1個の割合、1〜${boxCapacity}）`}
          description={
            unitsPerBox
              ? `保存済みの容積率では1箱に${unitsPerBox}個まで入ります`
              : '未設定の場合は空欄'
          }
          min={1}
          max={boxCapacity}
          step={1}
          value={data.volume_rate === '' ? '' : Number(data.volume_rate)}
          onChange={(value) => onFieldChange('volume_rate', value === '' ? '' : Number(value))}
          error={errText(errors.volume_rate)}
        />
        <NumberInput
          label="在庫下限数"
          description="未設定の場合は空欄。全倉庫の未引当数（在庫数 − 引当済み数）がこの数を下回ると、ダッシュボードと在庫一覧にアラートを表示します"
          min={0}
          step={1}
          value={data.low_stock_threshold === '' ? '' : Number(data.low_stock_threshold)}
          onChange={(value) =>
            onFieldChange('low_stock_threshold', value === '' ? '' : Number(value))
          }
          error={errText(errors.low_stock_threshold)}
        />
        <NumberInput
          label="価格（税抜・円）"
          description="注文登録時に単価として注文明細へ写されます。未設定の場合は空欄で、その商品を含む注文の金額は未設定として表示されます"
          min={0}
          step={1}
          value={data.price === '' ? '' : Number(data.price)}
          onChange={(value) => onFieldChange('price', value === '' ? '' : Number(value))}
          error={errText(errors.price)}
        />
        <NativeSelect
          label="消費税率"
          value={String(data.tax_rate)}
          onChange={(e) => onFieldChange('tax_rate', Number(e.target.value))}
          data={taxRates.map((rate) => ({ value: String(rate.value), label: rate.label }))}
          error={errText(errors.tax_rate)}
        />
        <NativeSelect
          label="既定仕入先"
          description="発注時に商品を選ぶと発注先へ自動補完されます（未設定でも可）"
          value={data.default_supplier_id}
          onChange={(e) => onFieldChange('default_supplier_id', e.target.value)}
          data={selectOptions(suppliers, '未設定')}
          error={errText(errors.default_supplier_id)}
        />
        <Stack gap="xs">
          <Text size="sm" fw={500}>
            商品画像
          </Text>
          {imagePreviewUrl ? (
            <Image
              src={imagePreviewUrl}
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
            description="PNG / JPEG / GIF / WebP、5MBまで。1枚だけ登録でき、選び直すと差し替わります"
            accept={imageAccept}
            value={data.image}
            onChange={(file) => onFieldChange('image', file)}
            error={errText(errors.image)}
            clearable
          />
          {data.image_url && !data.image && (
            <Checkbox
              label="画像を削除する"
              checked={data.remove_image}
              onChange={(e) => onFieldChange('remove_image', e.currentTarget.checked)}
            />
          )}
        </Stack>
        <Checkbox
          label="クーポン商品"
          description="クーポン情報を紐付けできる商品です。注文登録時に指定すると、有効なクーポンが確定して割引が適用されます"
          checked={data.coupon}
          onChange={(e) => onFieldChange('coupon', e.currentTarget.checked)}
        />
        <Checkbox
          label="メール便対応"
          checked={data.mail_delivery}
          onChange={(e) => onFieldChange('mail_delivery', e.currentTarget.checked)}
        />
        <Checkbox
          label="クール便が必要"
          description="メール便対応とは同時に設定できません"
          checked={data.cool_delivery}
          onChange={(e) => onFieldChange('cool_delivery', e.currentTarget.checked)}
          error={errText(errors.cool_delivery)}
        />
        <Checkbox
          label="割れ物"
          description="伝票に「割れ物」と表示します（同梱ルールには影響しません）"
          checked={data.fragile}
          onChange={(e) => onFieldChange('fragile', e.currentTarget.checked)}
        />
        <Checkbox
          label="危険物"
          description="通常品と同梱せず、危険物同士だけで箱を作ります。伝票にも表示します"
          checked={data.hazardous}
          onChange={(e) => onFieldChange('hazardous', e.currentTarget.checked)}
        />
        <Text size="xs" c="dimmed">
          メール便・クール便は商品マスターでの記録用フラグです
        </Text>
        <FormActions submitLabel={submitLabel} processing={processing} backHref="/products" />
      </Stack>
    </FormPaper>
  )
}
