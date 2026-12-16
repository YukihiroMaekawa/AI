import { useEffect, useMemo } from 'react'
import { useMasterForm } from '../../lib/useMasterForm'
import ProductFormView, { ProductFormData, ProductVariantForm } from './formView'
import type { LabeledOption, ValueOption } from '../../types'

export type { ProductFormData, ProductVariantForm } from './formView'

// コンテナコンポーネント: useForm による状態と送信を担当し、描画は View に委ねる
export default function ProductForm({
  initial,
  packingTypes,
  taxRates,
  suppliers,
  productPlans,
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
  taxRates: ValueOption<number>[]
  suppliers: LabeledOption[]
  productPlans: LabeledOption[]
  blankVariant: ProductVariantForm
  imageAccept: string
  boxCapacity: number
  url: string
  method: 'post' | 'patch'
  submitLabel: string
  codeReadOnly?: boolean
}) {
  const { data, errors, processing, submit, onFieldChange } = useMasterForm(initial, url, method)

  const onVariantsChange = (variants: ProductVariantForm[]) => {
    onFieldChange('product_variants_attributes', variants as never)
  }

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
      taxRates={taxRates}
      suppliers={suppliers}
      productPlans={productPlans}
      blankVariant={blankVariant}
      imageAccept={imageAccept}
      boxCapacity={boxCapacity}
      imagePreviewUrls={imagePreviewUrls}
      submitLabel={submitLabel}
      codeReadOnly={codeReadOnly}
      onFieldChange={onFieldChange}
      onVariantsChange={onVariantsChange}
      onSubmit={submit}
    />
  )
}
