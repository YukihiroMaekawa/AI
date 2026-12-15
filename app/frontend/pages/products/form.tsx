import { useEffect, useMemo } from 'react'
import { useMasterForm } from '../../lib/useMasterForm'
import ProductFormView, { ProductFormData } from './formView'
import type { LabeledOption, ValueOption } from '../../types'

export type { ProductFormData } from './formView'

// コンテナコンポーネント: useForm による状態と送信を担当し、描画は View に委ねる
export default function ProductForm({
  initial,
  packingTypes,
  taxRates,
  suppliers,
  productPlans,
  unitsPerBox,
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
  unitsPerBox: number | null
  imageAccept: string
  boxCapacity: number
  url: string
  method: 'post' | 'patch'
  submitLabel: string
  codeReadOnly?: boolean
}) {
  const { data, errors, processing, submit, onFieldChange } = useMasterForm(initial, url, method)

  // 選択中の画像ファイルのプレビュー（未選択なら保存済み画像を表示する）
  const selectedImageUrl = useMemo(
    () => (data.image ? URL.createObjectURL(data.image) : null),
    [data.image],
  )
  useEffect(() => {
    return () => {
      if (selectedImageUrl) URL.revokeObjectURL(selectedImageUrl)
    }
  }, [selectedImageUrl])

  return (
    <ProductFormView
      data={data}
      errors={errors}
      processing={processing}
      packingTypes={packingTypes}
      taxRates={taxRates}
      suppliers={suppliers}
      productPlans={productPlans}
      unitsPerBox={unitsPerBox}
      imageAccept={imageAccept}
      boxCapacity={boxCapacity}
      imagePreviewUrl={selectedImageUrl ?? data.image_url}
      submitLabel={submitLabel}
      codeReadOnly={codeReadOnly}
      onFieldChange={onFieldChange}
      onSubmit={submit}
    />
  )
}
