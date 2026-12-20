import { useEffect, useMemo } from 'react'
import { useMasterForm } from '../../lib/useMasterForm'
import { useNestedItems } from '../../lib/useNestedItems'
import ProductFormView from './formView'
import type { ProductFormData, ProductPlanOption, ProductVariantForm } from './form/types'
import type { LabeledOption, ValueOption } from '../../types'

export type { ProductFormData, ProductVariantForm } from './form/types'

// コンテナコンポーネント: useForm による状態と送信、商品特性の
// ネスト状態操作（useNestedItems）を担当し、描画は View に委ねる
export default function ProductForm({
  initial,
  packingTypes,
  packagingSizes,
  taxRates,
  suppliers,
  productPlans,
  venues,
  blankVariant,
  imageAccept,
  boxCapacity,
  url,
  method,
  submitLabel,
  codeReadOnly,
}: {
  initial: ProductFormData
  packingTypes: ValueOption[]
  packagingSizes: ValueOption[]
  taxRates: ValueOption<number>[]
  suppliers: LabeledOption[]
  productPlans: ProductPlanOption[]
  venues: LabeledOption[]
  blankVariant: ProductVariantForm
  imageAccept: string
  boxCapacity: number
  url: string
  method: 'post' | 'patch'
  submitLabel: string
  codeReadOnly?: boolean
}) {
  const { data, setData, errors, processing, submit, onFieldChange } = useMasterForm(
    initial,
    url,
    method,
  )

  const {
    onItemChange: onVariantChange,
    onAddItem: onAddVariant,
    onRemoveItem: onRemoveVariant,
  } = useNestedItems<ProductVariantForm>(
    data.product_variants_attributes,
    (variants) => setData('product_variants_attributes', variants),
    () => ({
      ...blankVariant,
      product_registry_attributes: { ...blankVariant.product_registry_attributes },
    }),
  )

  // 特性ごとに選択中の画像ファイルのプレビューを作る
  const imagePreviewUrls = useMemo(
    () =>
      data.product_variants_attributes.map((variant) =>
        variant.image ? URL.createObjectURL(variant.image) : null,
      ),
    [data.product_variants_attributes],
  )
  useEffect(() => {
    return () => {
      imagePreviewUrls.forEach((url) => {
        if (url) URL.revokeObjectURL(url)
      })
    }
  }, [imagePreviewUrls])

  return (
    <ProductFormView
      data={data}
      errors={errors}
      processing={processing}
      packingTypes={packingTypes}
      packagingSizes={packagingSizes}
      taxRates={taxRates}
      suppliers={suppliers}
      productPlans={productPlans}
      venues={venues}
      imageAccept={imageAccept}
      boxCapacity={boxCapacity}
      imagePreviewUrls={imagePreviewUrls}
      submitLabel={submitLabel}
      codeReadOnly={codeReadOnly}
      onFieldChange={onFieldChange}
      onVariantChange={onVariantChange}
      onAddVariant={onAddVariant}
      onRemoveVariant={onRemoveVariant}
      onSubmit={submit}
    />
  )
}
